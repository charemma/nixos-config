"""Tag films, series and audiobooks from the kids folders, so the kids profile may see them.

The kids profile only sees items carrying the tag (Jellyfin "allowed tags").
The folder an item lives in stays the single source of truth: the tag is added
for items under a kids folder and removed everywhere else. A collection has no
media folder of its own, so it is tagged when all of its members are.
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


def set_tag(key, admin, item, wanted):
    if wanted == (TAG in item.get("Tags", [])):
        return
    full = api(key, f"/Items/{item['Id']}?userId={admin}")
    tags = [t for t in full.get("Tags", []) if t != TAG]
    full["Tags"] = tags + [TAG] if wanted else tags
    api(key, f"/Items/{item['Id']}", full)
    print("tagged" if wanted else "untagged", item["Name"])


def in_kids_dir(item):
    return item.get("Path", "").startswith(KIDS_DIRS)


def list_items(key, query):
    # Without CollapseBoxSetItems=false Jellyfin returns a collection in place of
    # its films, which would then never be tagged.
    return api(key, f"/Items?Fields=Path,Tags&CollapseBoxSetItems=false&{query}")["Items"]


def main():
    key = Path(sys.argv[1]).read_text().strip()
    admin = next(u["Id"] for u in api(key, "/Users") if u["Policy"]["IsAdministrator"])
    for item in list_items(key, "Recursive=true&IncludeItemTypes=Movie,Series,AudioBook"):
        set_tag(key, admin, item, in_kids_dir(item))
    for collection in list_items(key, "Recursive=true&IncludeItemTypes=BoxSet"):
        members = list_items(key, f"userId={admin}&ParentId={collection['Id']}")
        set_tag(key, admin, collection, bool(members) and all(map(in_kids_dir, members)))


if __name__ == "__main__":
    main()
