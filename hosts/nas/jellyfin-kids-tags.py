"""Tag films and series from the kids folders, so the kids profile may see them.

The kids profile only sees items carrying the tag (Jellyfin "allowed tags").
The folder an item lives in stays the single source of truth: the tag is added
for items under a kids folder and removed everywhere else.
"""

import json
import os
import sys
import urllib.request
from pathlib import Path

JELLYFIN = "http://127.0.0.1:8096"
TAG = os.environ.get("KIDS_TAG", "kids")
KIDS_DIRS = tuple(d.rstrip("/") + "/" for d in os.environ["KIDS_DIRS"].split(":"))


def api(key, path, data=None):
    request = urllib.request.Request(
        JELLYFIN + path,
        data=json.dumps(data).encode() if data is not None else None,
        headers={"Authorization": f'MediaBrowser Token="{key}"', "Content-Type": "application/json"},
        method="POST" if data is not None else "GET",
    )
    body = urllib.request.urlopen(request, timeout=300).read()
    return json.loads(body) if body else None


def main():
    key = Path(sys.argv[1]).read_text().strip()
    admin = next(u["Id"] for u in api(key, "/Users") if u["Policy"]["IsAdministrator"])
    items = api(key, "/Items?Recursive=true&IncludeItemTypes=Movie,Series&Fields=Path,Tags")["Items"]
    for item in items:
        wanted = item.get("Path", "").startswith(KIDS_DIRS)
        if wanted == (TAG in item.get("Tags", [])):
            continue
        full = api(key, f"/Items/{item['Id']}?userId={admin}")
        tags = [t for t in full.get("Tags", []) if t != TAG]
        full["Tags"] = tags + [TAG] if wanted else tags
        api(key, f"/Items/{item['Id']}", full)
        print("tagged" if wanted else "untagged", item["Name"])


if __name__ == "__main__":
    main()
