"""Reject privileged or malformed client API keys before any app build."""
import base64
import json
import os
import re
import sys


def is_public_key(key):
    if re.fullmatch(r"sb_publishable_[A-Za-z0-9_-]+", key):
        return True
    # Legacy Supabase keys are JWTs. Accept only the anonymous role.
    try:
        parts = key.split(".")
        if len(parts) != 3 or any(not part for part in parts):
            return False
        payload = parts[1] + "=" * (-len(parts[1]) % 4)
        claims = json.loads(base64.urlsafe_b64decode(payload))
        return isinstance(claims, dict) and claims.get("role") == "anon"
    except (ValueError, TypeError, UnicodeError):
        return False


def main():
    key = os.environ.get("SUPABASE_ANON_KEY", "")
    if not is_public_key(key):
        print("::error::Client build requires a publishable or legacy anon Supabase key; privileged/invalid keys are forbidden.", file=sys.stderr)
        return 1
    print("Supabase client key type validated.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
