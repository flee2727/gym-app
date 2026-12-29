import base64
import json
import unittest
from validate_public_supabase_key import is_public_key


def synthetic_jwt(role):
    payload = base64.urlsafe_b64encode(json.dumps({"role": role}).encode()).decode().rstrip("=")
    return "header." + payload + ".signature"


class PublicKeyTests(unittest.TestCase):
    def test_public_keys(self):
        self.assertTrue(is_public_key("sb_publishable_test"))
        self.assertTrue(is_public_key(synthetic_jwt("anon")))

    def test_privileged_keys(self):
        self.assertFalse(is_public_key("sb_secret_test"))
        self.assertFalse(is_public_key(synthetic_jwt("service_role")))
        self.assertFalse(is_public_key(synthetic_jwt("authenticated")))

    def test_invalid_keys(self):
        for key in ("", "sb_publishable_", "bad", "a.b.c", "a.W10.c"):
            self.assertFalse(is_public_key(key))


if __name__ == "__main__":
    unittest.main()
