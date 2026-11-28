import os
import unittest
from unittest.mock import patch

os.environ.setdefault("FIREBASE_PROJECT_ID", "test-project")
os.environ.setdefault("ANDROID_FIREBASE_APP_ID", "test-android-app")
os.environ.setdefault("IOS_FIREBASE_APP_ID", "test-ios-app")
os.environ.setdefault("BACKEND_URL", "https://planner.example")

import main


class MobileGatewayTest(unittest.TestCase):
    def setUp(self):
        self.client = main.app.test_client()
        self.headers = {"X-Firebase-AppCheck": "client-token"}

    @patch("main.fetch_id_token")
    def test_missing_invalid_and_other_app_tokens_cannot_invoke_backend(self, identity):
        with patch("main.app_check.verify_token") as verify:
            self.assertEqual(self.client.post(main.route_path, json={}).status_code, 401)
            verify.assert_not_called()
            verify.side_effect = ValueError()
            self.assertEqual(self.client.post(main.route_path, headers=self.headers, json={}).status_code, 401)
            verify.side_effect = None
            verify.return_value = {"app_id": "different-app"}
            self.assertEqual(self.client.post(main.route_path, headers=self.headers, json={}).status_code, 403)
        identity.assert_not_called()

    @patch("main.requests.Session")
    @patch("main.fetch_id_token", return_value="service-identity")
    @patch("main.app_check.verify_token")
    def test_verified_search_forwards_only_server_identity_and_preserves_result(self, verify, identity, session):
        post = session.return_value.__enter__.return_value.post
        post.return_value.status_code = 200
        post.return_value.content = b'{"itineraries":[]}'
        post.return_value.headers = {"Content-Type": "application/json"}
        post.return_value.is_redirect = False
        query = {"origin": "HKG", "destination": "NRT"}
        for key in ("ANDROID_FIREBASE_APP_ID", "IOS_FIREBASE_APP_ID"):
            with self.subTest(platform=key):
                verify.return_value = {"app_id": os.environ[key]}
                result = self.client.post(main.route_path, headers=self.headers, json=query)
                self.assertEqual(result.status_code, 200)
                self.assertEqual(result.json, {"itineraries": []})
        self.assertEqual(identity.call_args.args[1], main.backend_url)
        self.assertEqual(post.call_args.args, (main.backend_url + main.route_path,))
        self.assertEqual(post.call_args.kwargs["headers"], {"Authorization": "Bearer service-identity"})
        self.assertEqual(post.call_args.kwargs["json"], query)
        self.assertFalse(post.call_args.kwargs["allow_redirects"])

    def test_gateway_exposes_only_route_search(self):
        self.assertEqual(self.client.get(main.route_path).status_code, 405)
        self.assertEqual(self.client.post("/api/v1/flights/search", json={}).status_code, 404)
