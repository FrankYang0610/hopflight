import os

import firebase_admin
import requests
from firebase_admin import app_check
from flask import Flask, Response, request
from google.auth.exceptions import GoogleAuthError
from google.auth.transport.requests import Request
from google.oauth2.id_token import fetch_id_token
from jwt.exceptions import PyJWKClientConnectionError, PyJWKClientError

app = Flask(__name__, static_folder=None)
app.config["MAX_CONTENT_LENGTH"] = 8192
firebase = firebase_admin.initialize_app(options={"projectId": os.environ["FIREBASE_PROJECT_ID"]})
mobile_app_ids = {os.environ["ANDROID_FIREBASE_APP_ID"]}
if ios_app_id := os.getenv("IOS_FIREBASE_APP_ID"):
    mobile_app_ids.add(ios_app_id)
backend_url = os.environ["BACKEND_URL"].rstrip("/")
route_path = "/api/v1/planner/routes"


@app.post(route_path)
def search():
    token = request.headers.get("X-Firebase-AppCheck")
    if not token:
        return {"detail": "An App Check token is required."}, 401
    try:
        claims = app_check.verify_token(token, app=firebase)
    except PyJWKClientConnectionError:
        return {"detail": "App verification is temporarily unavailable."}, 503
    except (ValueError, PyJWKClientError):
        return {"detail": "The App Check token is invalid or expired."}, 401
    if claims["app_id"] not in mobile_app_ids:
        return {"detail": "This app cannot access HopFlight."}, 403

    query = request.get_json()
    try:
        with requests.Session() as session:
            identity = fetch_id_token(Request(session=session), backend_url)
            response = session.post(
                backend_url + route_path, json=query, headers={"Authorization": f"Bearer {identity}"},
                timeout=(5, 380), allow_redirects=False,
            )
    except (GoogleAuthError, requests.RequestException):
        return {"detail": "The flight service is temporarily unavailable."}, 502
    if response.status_code in (401, 403) or response.is_redirect:
        return {"detail": "The gateway could not access the flight service."}, 502
    return Response(response.content, status=response.status_code, content_type=response.headers.get("Content-Type"))
