"""App Store Connect: inspect the app, or prepare a version and submit it for review.

The logs of this repository are public, so nothing personal or secret is printed.
"""
import base64
import hashlib
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

APP_ID = "6771648395"
HOST = "https://api.appstoreconnect.apple.com"
WHATS_NEW = (
    "A fresh new design with light and dark themes. Easier ways to find and compare "
    "doctors, hospitals and labs. Faster map. Fixes and improvements."
)
NOTES = (
    "Sign in with the demo account: enter the 10 digit mobile number given as the user name, "
    "request the code, then enter the fixed code given as the password. No SMS is needed."
)


def b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def token():
    key_id = os.environ["ASC_KEY_ID"]
    now = int(time.time())
    head = b64(json.dumps({"alg": "ES256", "kid": key_id, "typ": "JWT"}).encode())
    body = b64(json.dumps({"iss": os.environ["ASC_ISSUER_ID"], "iat": now,
                           "exp": now + 900, "aud": "appstoreconnect-v1"}).encode())
    key = os.path.expanduser(f"~/private_keys/AuthKey_{key_id}.p8")
    der = subprocess.run(["openssl", "dgst", "-sha256", "-sign", key],
                         input=f"{head}.{body}".encode(), capture_output=True, check=True).stdout
    # DER sequence of two integers -> the fixed 64 byte form.
    i = 2 if der[1] < 0x80 else 2 + (der[1] & 0x7F)
    raw = b""
    for _ in range(2):
        n = der[i + 1]
        raw += der[i + 2:i + 2 + n].lstrip(b"\0").rjust(32, b"\0")
        i += 2 + n
    return f"{head}.{body}.{b64(raw)}"


def call(method, path, data=None, ok_missing=False):
    req = urllib.request.Request(
        HOST + path, method=method,
        data=json.dumps({"data": data}).encode() if data is not None else None,
        headers={"Authorization": f"Bearer {token()}", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            text = r.read()
            return json.loads(text) if text else {}
    except urllib.error.HTTPError as e:
        if e.code == 404 and ok_missing:
            return {"data": None}
        print(f"Apple refused {method} {path.split('?')[0]} ({e.code})")
        try:
            for err in json.loads(e.read())["errors"]:
                print(" -", err.get("code"), "|", err.get("detail"))
                for where, more in (err.get("meta", {}).get("associatedErrors") or {}).items():
                    for m in more:
                        print("   *", where, m.get("code"), "|", m.get("detail"))
        except Exception:
            print(" (no readable detail)")
        sys.exit(1)


def versions():
    return call("GET", f"/v1/apps/{APP_ID}/appStoreVersions?filter[platform]=IOS&limit=10")["data"]


def find_build(number):
    found = call("GET", "/v1/builds?" + urllib.parse.urlencode(
        {"filter[app]": APP_ID, "filter[version]": number}))["data"]
    return found[0] if found else None


def review_detail(version_id):
    return call("GET", f"/v1/appStoreVersions/{version_id}/appStoreReviewDetail", ok_missing=True).get("data")


def localizations(version_id):
    return call("GET", f"/v1/appStoreVersions/{version_id}/appStoreVersionLocalizations?limit=50")["data"]


def open_submissions():
    return call("GET", f"/v1/reviewSubmissions?filter[app]={APP_ID}&filter[platform]=IOS&limit=20")["data"]


def report(number):
    for v in versions():
        a = v["attributes"]
        print(f"Version {a['versionString']}: {a.get('appStoreState')} (release: {a.get('releaseType')})")
        d = review_detail(v["id"])
        if d:
            filled = sorted(k for k, val in d["attributes"].items() if val not in (None, "", False))
            print("  review details filled:", ", ".join(filled))
        else:
            print("  review details: none")
        for loc in localizations(v["id"]):
            a = loc["attributes"]
            sets = call("GET", f"/v1/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets?limit=50")["data"]
            shown = []
            for s in sets:
                shots = call("GET", f"/v1/appScreenshotSets/{s['id']}/appScreenshots?limit=20")["data"]
                shown.append(f"{s['attributes']['screenshotDisplayType']}={len(shots)}")
            print(f"  {a['locale']}: whatsNew {'set' if a.get('whatsNew') else 'empty'}; screenshots {', '.join(shown) or 'none'}")
    b = find_build(number)
    print("Build", number, "->", b["attributes"]["processingState"] if b else "not found",
          "| non-exempt encryption:", b["attributes"].get("usesNonExemptEncryption") if b else "-")
    for s in open_submissions():
        print("Review submission:", s["attributes"].get("state"))


def submit(version, number):
    build = find_build(number)
    if not build or build["attributes"]["processingState"] != "VALID":
        sys.exit("The build is not ready")
    existing = versions()
    editable = ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY")
    target = next((v for v in existing if v["attributes"].get("appStoreState") in editable), None)
    attrs = {"versionString": version, "releaseType": "MANUAL"}
    if target:
        call("PATCH", f"/v1/appStoreVersions/{target['id']}",
             {"type": "appStoreVersions", "id": target["id"], "attributes": attrs})
    else:
        target = call("POST", "/v1/appStoreVersions", {
            "type": "appStoreVersions", "attributes": dict(attrs, platform="IOS"),
            "relationships": {"app": {"data": {"type": "apps", "id": APP_ID}}}})["data"]
    vid = target["id"]
    print("Version ready, release set to manual")
    call("PATCH", f"/v1/appStoreVersions/{vid}/relationships/build", {"type": "builds", "id": build["id"]})
    print("Build selected")
    for loc in localizations(vid):
        call("PATCH", f"/v1/appStoreVersionLocalizations/{loc['id']}",
             {"type": "appStoreVersionLocalizations", "id": loc["id"], "attributes": {"whatsNew": WHATS_NEW}})
        print("What's New set for", loc["attributes"]["locale"])

    contact_keys = ("contactFirstName", "contactLastName", "contactPhone", "contactEmail")
    detail = review_detail(vid)
    contact = {k: (detail or {}).get("attributes", {}).get(k) for k in contact_keys}
    for old in existing:
        if all(contact.values()):
            break
        prev = review_detail(old["id"])
        if prev:
            for k in contact_keys:
                contact[k] = contact[k] or prev["attributes"].get(k)
    missing = [k for k, val in contact.items() if not val]
    if missing:
        sys.exit("No App Review contact to copy: " + ", ".join(missing))
    attrs = dict(contact, demoAccountRequired=True, notes=NOTES,
                 demoAccountName=os.environ["REVIEW_PHONE"], demoAccountPassword=os.environ["REVIEW_CODE"])
    if detail:
        call("PATCH", f"/v1/appStoreReviewDetails/{detail['id']}",
             {"type": "appStoreReviewDetails", "id": detail["id"], "attributes": attrs})
    else:
        call("POST", "/v1/appStoreReviewDetails", {
            "type": "appStoreReviewDetails", "attributes": attrs,
            "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}})
    print("App Review sign-in saved")

    sub = next((s for s in open_submissions() if s["attributes"].get("state") == "READY_FOR_REVIEW"), None)
    if not sub:
        sub = call("POST", "/v1/reviewSubmissions", {
            "type": "reviewSubmissions", "attributes": {"platform": "IOS"},
            "relationships": {"app": {"data": {"type": "apps", "id": APP_ID}}}})["data"]
    items = call("GET", f"/v1/reviewSubmissions/{sub['id']}/items?include=appStoreVersion")["data"]
    if not any(((i.get("relationships", {}).get("appStoreVersion") or {}).get("data") or {}).get("id") == vid
               for i in items):
        call("POST", "/v1/reviewSubmissionItems", {
            "type": "reviewSubmissionItems",
            "relationships": {"reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub["id"]}},
                              "appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}})
    call("PATCH", f"/v1/reviewSubmissions/{sub['id']}",
         {"type": "reviewSubmissions", "id": sub["id"], "attributes": {"submitted": True}})
    print("SUBMITTED FOR REVIEW")


EDITABLE = ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY")
SHOT_SETS = {"APP_IPHONE_65": "store-images/iphone-65", "APP_IPAD_PRO_3GEN_129": "store-images/ipad-13"}


def editable_version(version):
    target = next((v for v in versions() if v["attributes"]["versionString"] == version
                   and v["attributes"].get("appStoreState") in EDITABLE), None)
    if not target:
        sys.exit(f"No editable version {version}")
    return target


def select_build(version, number):
    """Attach a processed build to the prepared version. Does not submit."""
    build = find_build(number)
    if not build or build["attributes"]["processingState"] != "VALID":
        sys.exit("The build is not ready")
    vid = editable_version(version)["id"]
    call("PATCH", f"/v1/appStoreVersions/{vid}/relationships/build", {"type": "builds", "id": build["id"]})
    print("Build", number, "selected for", version)


def upload_shots(version):
    """Replace the screenshots of the prepared version with the files in store-images/. Does not submit."""
    target = editable_version(version)
    for loc in localizations(target["id"]):
        sets = {s["attributes"]["screenshotDisplayType"]: s for s in
                call("GET", f"/v1/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets?limit=50")["data"]}
        for kind, folder in SHOT_SETS.items():
            files = sorted(f for f in os.listdir(folder) if f.endswith(".png"))
            s = sets.get(kind) or call("POST", "/v1/appScreenshotSets", {
                "type": "appScreenshotSets", "attributes": {"screenshotDisplayType": kind},
                "relationships": {"appStoreVersionLocalization": {
                    "data": {"type": "appStoreVersionLocalizations", "id": loc["id"]}}}})["data"]
            for old in call("GET", f"/v1/appScreenshotSets/{s['id']}/appScreenshots?limit=50")["data"]:
                call("DELETE", f"/v1/appScreenshots/{old['id']}")
            ids = []
            for name in files:
                with open(os.path.join(folder, name), "rb") as fh:
                    data = fh.read()
                shot = call("POST", "/v1/appScreenshots", {
                    "type": "appScreenshots", "attributes": {"fileName": name, "fileSize": len(data)},
                    "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": s["id"]}}}})["data"]
                for op in shot["attributes"]["uploadOperations"]:
                    part = data[op["offset"]:op["offset"] + op["length"]]
                    req = urllib.request.Request(op["url"], data=part, method=op["method"],
                                                 headers={h["name"]: h["value"] for h in op.get("requestHeaders") or []})
                    urllib.request.urlopen(req, timeout=120).read()
                call("PATCH", f"/v1/appScreenshots/{shot['id']}", {
                    "type": "appScreenshots", "id": shot["id"],
                    "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}})
                ids.append(shot["id"])
            call("PATCH", f"/v1/appScreenshotSets/{s['id']}/relationships/appScreenshots",
                 [{"type": "appScreenshots", "id": i} for i in ids])
            print(f"{loc['attributes']['locale']} {kind}: {len(ids)} uploaded")
            states = []
            for _ in range(30):
                states = [(x["attributes"].get("assetDeliveryState") or {}).get("state") for x in
                          call("GET", f"/v1/appScreenshotSets/{s['id']}/appScreenshots?limit=50")["data"]]
                if all(st in ("COMPLETE", "FAILED") for st in states):
                    break
                time.sleep(10)
            print("  states:", ", ".join(str(st) for st in states))


def testflight():
    """Public TestFlight link: newest valid build goes to the group 'Public testers'. Does not touch the App Store version."""
    builds = call("GET", "/v1/builds?" + urllib.parse.urlencode(
        {"filter[app]": APP_ID, "sort": "-uploadedDate", "limit": 5}))["data"]
    build = next((b for b in builds if b["attributes"]["processingState"] == "VALID" and not b["attributes"].get("expired")), None)
    if not build:
        sys.exit("No processed build yet, try again in a few minutes")
    print("Newest valid build:", build["attributes"]["version"])
    detail = call("GET", f"/v1/builds/{build['id']}/buildBetaDetail", ok_missing=True).get("data") or {}
    a = detail.get("attributes", {})
    print("Beta state: internal", a.get("internalBuildState"), "| external", a.get("externalBuildState"))
    groups = call("GET", f"/v1/apps/{APP_ID}/betaGroups?limit=50")["data"]
    group = next((g for g in groups if g["attributes"]["name"] == "Public testers"), None)
    if not group:
        group = call("POST", "/v1/betaGroups", {
            "type": "betaGroups",
            "attributes": {"name": "Public testers", "publicLinkEnabled": True, "publicLinkLimitEnabled": False,
                           "feedbackEnabled": True},
            "relationships": {"app": {"data": {"type": "apps", "id": APP_ID}}}})["data"]
    elif not group["attributes"].get("publicLinkEnabled"):
        group = call("PATCH", f"/v1/betaGroups/{group['id']}", {
            "type": "betaGroups", "id": group["id"], "attributes": {"publicLinkEnabled": True}})["data"]
    call("POST", f"/v1/betaGroups/{group['id']}/relationships/builds", [{"type": "builds", "id": build["id"]}])
    print("Build added to Public testers")
    try:
        call("POST", "/v1/betaAppReviewSubmissions", {
            "type": "betaAppReviewSubmissions",
            "relationships": {"build": {"data": {"type": "builds", "id": build["id"]}}}})
        print("Sent for TestFlight review")
    except SystemExit:
        print("Review submission not accepted (may already be approved or in review)")
    group = call("GET", f"/v1/betaGroups/{group['id']}")["data"]
    print("PUBLIC LINK:", group["attributes"].get("publicLink"))


if __name__ == "__main__":
    mode, version, number = sys.argv[1:4]
    if mode == "testflight":
        testflight()
        sys.exit(0)
    if mode == "submit":
        submit(version, number)
    elif mode == "shots":
        upload_shots(version)
    elif mode == "select":
        select_build(version, number)
    report(number)
