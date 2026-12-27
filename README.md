# Armoire

A home stock app for iPhone. Sort skin care, makeup, hair products, sewing, knitting or anything else into categories and subcategories, and see what you have, where it is and what’s running out.

- **Categories inside categories,** as deep as you like, with 35 hand-drawn pictures to choose from. You can rename, arrange, move and delete them.
- **Items** with a photo, brand, shade or size, amount, unit, place and notes.
- **Running low:** choose a number for an item, and it goes on the shopping list when you reach it.
- **Dates:** a use-by date, or the day you opened something and how many months it lasts.
- **Find** searches names, brands, shades, places and categories.
- **Backups** to a file or automatically to a folder. Everything else stays on the device.

## Install

Add this source in BariStore under **Featured → Sources**, then install Armoire. It needs iOS 17 or later.

```
https://raw.githubusercontent.com/Alec-Vitalievich/armoire/gh-pages/source.json
```

The [releases](https://github.com/Alec-Vitalievich/armoire/releases) also have the IPA, which is unsigned.

## Checks

```sh
swiftc App/AppLook.swift App/BackupLog.swift App/Domain.swift Tests/BackupTests.swift Tests/LogicTests.swift -o /tmp/armoire-checks
/tmp/armoire-checks
```

The FlowTests target uses the app in a simulator and takes the screenshots.

The pictures are drawn by `Tools/pictures.py`.

## Releases

Push a higher version and build number in `App/Info.plist` to `main`. The “Publish to BariStore” workflow runs the checks, builds the IPA, makes the release and adds it to the source. The commit’s first line becomes the release note.
