"""Uploads assets/audio to your Roblox account and writes the ids into src/shared/SoundConfig.luau.

    ROBLOX_API_KEY=... python3 tools/audio/upload.py --user 123456        (or --group 123456)

Make the key at https://create.roblox.com/dashboard/credentials with the "Assets" API, read and write.
Use the account or group that owns the game, or the game may not be allowed to play the sounds.
Sounds that already have an id are skipped, so it is safe to run again if it stops half way."""
import argparse, json, os, re, sys, time, urllib.error, urllib.request, uuid

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."))
CONFIG = os.path.join(ROOT, "src/shared/SoundConfig.luau")
API = "https://apis.roblox.com/assets/v1"
LINE = re.compile(r'\{ id = (\d+), file = "(\w+)"')


def call(key, url, body=None, kind=None):
    request = urllib.request.Request(url, data=body, headers={"x-api-key": key, **({"Content-Type": kind} if kind else {})})
    for attempt in range(5):
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                return json.load(response)
        except urllib.error.HTTPError as error:
            if error.code == 429 and attempt < 4:  # too many at once: wait and try again
                time.sleep(5 * (attempt + 1))
                continue
            sys.exit(f"Roblox refused ({error.code}): {error.read().decode(errors='replace')[:400]}")


def upload(key, creator, name):
    details = {"assetType": "Audio", "displayName": name.replace("_", " ")[:50], "description": "Delivery game sound", "creationContext": {"creator": creator}}
    edge = uuid.uuid4().hex
    with open(os.path.join(ROOT, "assets/audio", name + ".ogg"), "rb") as f:
        sound = f.read()
    body = (f'--{edge}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{json.dumps(details)}\r\n'
            f'--{edge}\r\nContent-Disposition: form-data; name="fileContent"; filename="{name}.ogg"\r\nContent-Type: audio/ogg\r\n\r\n').encode() + sound + f"\r\n--{edge}--\r\n".encode()
    operation = call(key, f"{API}/assets", body, f"multipart/form-data; boundary={edge}")
    for _ in range(40):
        if operation.get("done"):
            if "response" not in operation:
                sys.exit(f"{name}: {operation}")
            return int(operation["response"]["assetId"])
        time.sleep(1.5)
        operation = call(key, f"{API}/{operation['path']}")
    sys.exit(f"{name}: Roblox is still processing it. Run this again later.")


def fill(source, name, asset):
    return re.sub(r'\{ id = 0, file = "' + name + '"', f'{{ id = {asset}, file = "{name}"', source)


def main():
    args = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    who = args.add_mutually_exclusive_group(required=True)
    who.add_argument("--user", type=int)
    who.add_argument("--group", type=int)
    args.add_argument("--list", action="store_true", help="show what would be uploaded, and stop")
    args = args.parse_args()
    with open(CONFIG) as f:
        waiting = [name for asset, name in LINE.findall(f.read()) if asset == "0"]
    if args.list:
        return print("\n".join(waiting) or "Nothing left to upload.")
    key = os.environ.get("ROBLOX_API_KEY") or sys.exit("Set ROBLOX_API_KEY first (see the top of this file).")
    creator = {"userId": str(args.user)} if args.user else {"groupId": str(args.group)}
    for i, name in enumerate(waiting, 1):
        asset = upload(key, creator, name)
        with open(CONFIG) as f:  # saved after every file, so nothing is lost if this stops
            source = f.read()
        with open(CONFIG, "w") as f:
            f.write(fill(source, name, asset))
        print(f"{i}/{len(waiting)}  {name}  {asset}")
    print("Done. Rebuild the place (rojo build) or sync it, and publish.")


if __name__ == "__main__":
    main()
