# Armoire

A home stock app for iPhone. Sort skin care, makeup, hair products, sewing, knitting or anything else into categories and subcategories, and see what you have, where it is and what’s running out.

- **Categories inside categories,** as deep as you like, with 35 hand-drawn pictures to choose from. You can rename, arrange, move and delete them.
- **Items** with a photo, brand, shade or size, amount, unit, place and notes.
- **Running low:** choose a number for an item, and it goes on the shopping list when you reach it.
- **Dates:** a use-by date, or the day you opened something and how many months it lasts.
- **Find** searches names, brands, shades, places and categories.
- **Backups** to a file or automatically to a folder. Everything else stays on the device.

## Checks

```sh
swiftc App/AppLook.swift App/BackupLog.swift App/Domain.swift Tests/BackupTests.swift Tests/LogicTests.swift -o /tmp/armoire-checks
/tmp/armoire-checks
```

The FlowTests target uses the app in a simulator and takes the screenshots.

The pictures are drawn by `Tools/pictures.py`.
