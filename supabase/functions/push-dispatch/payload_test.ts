import { notificationPayload } from "./payload.ts";

Deno.test("Android privacy, Apple alert headers and expiry", () => {
  const payload = notificationPayload("synthetic-device", "notice-1", 1_000_000);
  const message = payload.message;
  if (message.token !== "synthetic-device") throw new Error("Wrong recipient");
  if (message.notification.title !== "H2HFITNESS" ||
      message.notification.body !== "Yeni bildirimin var.") throw new Error("Non-generic content");
  if (message.android.notification.visibility !== "PRIVATE" ||
      message.android.ttl !== "300s" || message.android.notification.tag !== "notice-1") {
    throw new Error("Android delivery settings changed");
  }
  if (message.apns.headers["apns-push-type"] !== "alert" ||
      message.apns.headers["apns-priority"] !== "10" ||
      message.apns.headers["apns-expiration"] !== "1300" ||
      message.apns.payload.aps.sound !== "default") throw new Error("Wrong Apple delivery settings");
  if (JSON.stringify(message.apns).includes("notice-1")) throw new Error("Internal ID leaked to APNs");
});
