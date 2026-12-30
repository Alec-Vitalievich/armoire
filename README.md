# Armoire

A home stock app for iPhone. Sort skin care, makeup, hair products, sewing, knitting or anything else into categories and subcategories, and see what you have, where it is and what’s running out.

- **Categories inside categories,** as deep as you like, with 35 hand-drawn pictures to choose from. You can rename, arrange, move and delete them.
- **Items** with a photo, brand, shade or size, amount, unit, place and notes.
- **Add several** at once by typing or pasting a list, one on each line.
- **Running low:** choose a number for an item, and it goes on the shopping list when you reach it.
- **Places:** see what’s kept on each shelf or in each box, and rename a place on everything at once.
- **Choose items** to move, list or delete them together. Deleted items can come back for 30 days.
- **Used up:** note when you open and finish something, see how long it usually lasts, and say whether you’d buy it again.
- **Shopping list:** one tap ticks something off and adds it to your stock. Untick it if you change your mind.
- **Barcodes:** scan one to find an item, change how many you have or tick it off your list. It’s all done on the device, so a new barcode needs its item’s name once.
- **Dates:** a use-by date, or the day you opened something and how many months it lasts, with reminders if you want them.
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
