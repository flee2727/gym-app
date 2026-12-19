// Trusted scheduled entry point. Never put service credentials in Flutter.
import { createClient } from "npm:@supabase/supabase-js@2.49.4";
type Account = { client_email: string; private_key: string; project_id: string };
type Delivery = { notification_id: string; token: string; attempt: number };
const json = (status: number, body: object) => Response.json(body,{status});
const utf8 = new TextEncoder();
function base64url(bytes: Uint8Array): string {
  return btoa(String.fromCharCode(...bytes)).replaceAll("+","-").replaceAll("/","_").replace(/=+$/,"");
}
function sameSecret(a:string,b:string):boolean {
  const left=utf8.encode(a),right=utf8.encode(b);
  let different=left.length^right.length;
  for(let i=0;i<right.length;i++)different|=(left[i]??0)^right[i];
  return different===0;
}
async function accessToken(account: Account): Promise<string> {
  const now=Math.floor(Date.now()/1000);
  const header=base64url(utf8.encode(JSON.stringify({alg:"RS256",typ:"JWT"})));
  const claims=base64url(utf8.encode(JSON.stringify({iss:account.client_email,scope:"https://www.googleapis.com/auth/firebase.messaging",aud:"https://oauth2.googleapis.com/token",iat:now,exp:now+600})));
  const pem=account.private_key.replace(/-----[^-]+-----/g,"").replace(/\s/g,"");
  const key=await crypto.subtle.importKey("pkcs8",Uint8Array.from(atob(pem),c=>c.charCodeAt(0)),{name:"RSASSA-PKCS1-v1_5",hash:"SHA-256"},false,["sign"]);
  const signature=await crypto.subtle.sign("RSASSA-PKCS1-v1_5",key,utf8.encode(header+"."+claims));
  const result=await fetch("https://oauth2.googleapis.com/token",{method:"POST",body:new URLSearchParams({grant_type:"urn:ietf:params:oauth:grant-type:jwt-bearer",assertion:header+"."+claims+"."+base64url(new Uint8Array(signature))}),signal:AbortSignal.timeout(10000)});
  if(!result.ok)throw new Error("Sender credentials rejected");
  const data=await result.json();
  if(typeof data.access_token!=="string")throw new Error("Access token unavailable");
  return data.access_token;
}
Deno.serve(async(req:Request)=>{
  if(req.method!=="POST")return json(405,{error:"method"});
  const secret=Deno.env.get("PUSH_DISPATCH_SECRET")??"";
  if(secret.length<32||!sameSecret(req.headers.get("x-push-secret")??"",secret))return json(401,{error:"unauthorized"});
  const credentials=Deno.env.get("FCM_SERVICE_ACCOUNT_JSON");
  const url=Deno.env.get("SUPABASE_URL");
  const key=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if(!credentials||!url||!key)return json(503,{error:"sender_not_configured"});
  try{
    const account=JSON.parse(credentials) as Account;
    if(!/^[a-z0-9-]+$/.test(account.project_id)||!account.client_email||!account.private_key)return json(503,{error:"sender_not_configured"});
    const bearer=await accessToken(account);
    // Provider-only preflight: never query the delivery queue or deliver a notification.
    if(req.headers.get("x-push-dry-run")==="true"){
      const res=await fetch("https://fcm.googleapis.com/v1/projects/"+account.project_id+"/messages:send",{
        method:"POST",headers:{"Authorization":"Bearer "+bearer,"Content-Type":"application/json"},
        body:JSON.stringify({validate_only:true,message:{topic:"h2h-provider-preflight",notification:{title:"H2HFITNESS",body:"Configuration check"}}}),
        signal:AbortSignal.timeout(10000),
      });
      return res.ok ? json(200,{validated:true,delivered:0}) : json(503,{validated:false,provider_status:res.status});
    }
    const db=createClient(url,key,{auth:{persistSession:false,autoRefreshToken:false}});
    const {data,error}=await db.rpc("claim_push_deliveries");
    if(error)return json(500,{error:"queue_unavailable"});
    let sent=0,failed=0;
    const rows=(data??[]) as Delivery[];
    for(let i=0;i<rows.length;i+=5){
      await Promise.all(rows.slice(i,i+5).map(async(row)=>{
        try{
          // Recheck ownership and unread status after claiming. Lock-screen content is generic.
          const {data:device}=await db.from("push_devices").select("user_id").eq("token",row.token).maybeSingle();
          const {data:notice}=await db.from("notification_outbox").select("recipient_id,read_at").eq("id",row.notification_id).maybeSingle();
          if(!device||!notice||notice.read_at||device.user_id!==notice.recipient_id)return;
          const res=await fetch("https://fcm.googleapis.com/v1/projects/"+account.project_id+"/messages:send",{
            method:"POST",headers:{"Authorization":"Bearer "+bearer,"Content-Type":"application/json"},
            body:JSON.stringify({message:{token:row.token,notification:{title:"H2HFITNESS",body:"Yeni bildirimin var."},
              android:{priority:"high",ttl:"300s",notification:{visibility:"PRIVATE",tag:row.notification_id}}}}),signal:AbortSignal.timeout(8000),
          });
          if(res.ok){
            const {error:saveError}=await db.from("push_deliveries").update({delivered_at:new Date().toISOString()}).eq("notification_id",row.notification_id).eq("token",row.token);
            if(saveError)failed++;else sent++;
          }else{
            failed++;
            const payload=await res.json().catch(()=>null);
            if(payload?.error?.details?.some((d:{errorCode?:string})=>d.errorCode==="UNREGISTERED"))await db.from("push_devices").delete().eq("token",row.token);
          }
        }catch(_){failed++;}
      }));
    }
    return json(200,{sent,failed});
  }catch(_){return json(503,{error:"sender_unavailable"});}
});
