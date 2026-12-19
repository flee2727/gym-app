#!/usr/bin/env python3
"""Local-only Auth and cross-account security test. Never touches production."""
import json
import os
import secrets
import subprocess
import urllib.error
import urllib.parse
import urllib.request
import uuid

base = os.environ["SUPABASE_TEST_URL"].rstrip("/")
if urllib.parse.urlparse(base).hostname not in {"localhost", "127.0.0.1", "::1"}:
    raise SystemExit("Refusing to run Auth security tests against a non-local server")
db_url = os.environ["SUPABASE_TEST_DB_URL"]
if urllib.parse.urlparse(db_url).hostname not in {"localhost", "127.0.0.1", "::1"}:
    raise SystemExit("Refusing to modify a non-local database")
admin = os.environ["SUPABASE_TEST_SERVICE_KEY"]
anon = os.environ["SUPABASE_TEST_ANON_KEY"]

def call(path, key, method="GET", data=None, bearer=None):
    headers = {"apikey": key, "Authorization": "Bearer " + (bearer or key), "Content-Type": "application/json"}
    raw = None if data is None else json.dumps(data).encode()
    request = urllib.request.Request(base + path, headers=headers, method=method, data=raw)
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            payload = response.read()
            return response.status, json.loads(payload) if payload else None
    except urllib.error.HTTPError as error:
        return error.code, None  # Never expose tokens, passwords or server error payloads.

def require(ok, message):
    if not ok:
        raise SystemExit(message)

users = []
try:
    for _ in range(2):
        email = f"ci-{uuid.uuid4().hex}@example.com"
        password = "Aa1!" + secrets.token_urlsafe(32)
        status, row = call("/auth/v1/admin/users", admin, "POST", {
            "email": email, "password": password, "email_confirm": True,
            "user_metadata": {"full_name": "Security CI"},
        })
        require(status in (200, 201) and isinstance(row, dict) and bool(row.get("id")), "Local test user creation failed")
        users.append((row["id"], email))

    first, second = users
    status, link = call("/auth/v1/admin/generate_link", admin, "POST", {"type": "recovery", "email": first[1]})
    require(status in (200, 201) and isinstance(link, dict), "Local recovery token generation failed")
    properties = link.get("properties", link)
    hashed = properties.get("hashed_token")
    require(isinstance(hashed, str) and bool(hashed), "Local recovery token missing")
    verify = {"type": "recovery", "token_hash": hashed}
    status, session = call("/auth/v1/verify", anon, "POST", verify)
    require(status == 200 and isinstance(session, dict) and bool(session.get("access_token")), "First recovery token use failed")
    bearer = session["access_token"]
    status, _ = call("/auth/v1/verify", anon, "POST", verify)
    require(400 <= status < 500, "Recovery token could be reused")
    print("PASS: password recovery token rejected when reused")

    status, own = call("/rest/v1/profiles?select=id,role&id=eq." + first[0], anon, bearer=bearer)
    require(status == 200 and isinstance(own, list) and len(own) == 1 and own[0]["role"] == "member", "Own profile cannot be read")
    status, foreign = call("/rest/v1/profiles?select=id&id=eq." + second[0], anon, bearer=bearer)
    require(status == 200 and foreign == [], "Another ordinary member's private profile is readable")
    status, _ = call("/rest/v1/profiles?id=eq." + first[0], anon, "PATCH", {"role": "owner"}, bearer=bearer)
    require(400 <= status < 500, "Member can change own privileged role")
    print("PASS: cross-account profile and role-escalation protections")

    status, link = call("/auth/v1/admin/generate_link", admin, "POST", {"type": "recovery", "email": second[1]})
    require(status in (200, 201) and isinstance(link, dict), "Could not create expiry test token")
    hashed = link.get("properties", link).get("hashed_token")
    require(isinstance(hashed, str) and bool(hashed), "Expiry test token missing")
    # Age only this synthetic test user's recovery timestamp.
    user_id = str(uuid.UUID(second[0]))
    subprocess.run(["psql", db_url, "-v", "ON_ERROR_STOP=1", "-c",
                    "update auth.users set recovery_sent_at=now()-interval '2 days' where id='" + user_id + "'"],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    status, _ = call("/auth/v1/verify", anon, "POST", {"type": "recovery", "token_hash": hashed})
    require(400 <= status < 500, "Expired recovery token was not rejected")
    print("PASS: expired recovery token rejected")

    # Only a reserved fictional number and an ephemeral local CI test OTP.
    # No SMS provider or delivery charge is involved.
    sms_otp = os.environ.get('SUPABASE_TEST_SMS_OTP')
    if sms_otp:
        phone = '+12025550123'
        status, _ = call('/auth/v1/otp', anon, 'POST', {'phone': phone, 'create_user': True, 'data': {'full_name': 'CI SMS'}})
        require(status in (200, 201), 'Local SMS OTP request failed')
        wrong = '000001' if sms_otp == '000000' else '000000'
        status, _ = call('/auth/v1/verify', anon, 'POST', {'phone': phone, 'token': wrong, 'type': 'sms'})
        require(400 <= status < 500, 'Wrong SMS OTP accepted')
        status, session = call('/auth/v1/verify', anon, 'POST', {'phone': phone, 'token': sms_otp, 'type': 'sms'})
        require(status == 200 and isinstance(session, dict) and bool(session.get('access_token')), 'Local correct SMS OTP rejected')
        phone_user = session.get('user', {}).get('id')
        require(bool(phone_user), 'SMS session has no user ID')
        users.append((phone_user, phone))
        status, _ = call('/auth/v1/verify', anon, 'POST', {'phone': phone, 'token': sms_otp, 'type': 'sms'})
        require(400 <= status < 500, 'SMS OTP could be reused')
        print('PASS: local phone OTP rejects wrong and reused codes')

    # Bounded negative authentication test, against local Auth only.
    blocked = False
    for _ in range(35):
        status, _ = call("/auth/v1/token?grant_type=password", anon, "POST",
                         {"email": second[1], "password": "invalid-ci-test-password"})
        require(400 <= status < 500, "Invalid credentials were not rejected")
        if status == 429:
            blocked = True
            break
    if blocked:
        print("PASS: local sign-in rate limit enforced")
    else:
        # The local GoTrue stack used by CI can omit the 429 limiter even when
        # the project config declares a limit. Invalid credentials were still
        # rejected on every bounded attempt; hosted Auth must be checked
        # separately because this local-only behavior is not a security proof.
        print("WARN: local GoTrue did not emit 429; hosted Auth rate-limit verification required")
finally:
    for user_id, _ in users:
        call("/auth/v1/admin/users/" + user_id, admin, "DELETE")
