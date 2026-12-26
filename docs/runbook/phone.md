# Phone

[← Runbook](README.md)

```mermaid
flowchart LR
    A[1 Build] --> B[2 Connect] --> C[3 Back up the save] --> D[4 Install] --> E[5 Check the save] --> F[6 Try it]
```

## 1. Build the App

| Command | Makes | Name on the phone | App ID |
| :--- | :--- | :--- | :--- |
| `tools/windows.sh apk` | `build/captain-chuckaway-dev.apk` | Captain Chuckaway | `com.example.captainchuckaway` |
| `tools/windows.sh apk Ship` | `build/chuckaway-ship.apk` | Chuckaway Ship | `com.example.captainchuckaway.ship` |

A name such as `Ship` makes a separate app with its own save, so two versions can sit side by side. A build takes about half a minute.

**The steps below are for Chuckaway Ship.** For the plain app, use its App ID in step 2 and its file in step 4.

## 2. Connect the Phone

Run this first, and keep using the same terminal for the steps below. Put your phone's Wi-Fi address (IP address) in first. It is under **Settings → About phone → Status information**.

```bash
adb=/mnt/c/code/tools/godot-4.8/android/sdk/platform-tools/adb.exe; phone=YOUR-PHONE-ADDRESS:5555; app=com.example.captainchuckaway.ship
```

```bash
$adb connect $phone
```

It worked if it says `connected` or `already connected`.

### First time, or after the phone restarts

1. On the phone, open **Settings → About phone → Software information** and tap **Build number** seven times.
2. Turn on **USB debugging** in **Developer options**.
3. Plug the phone in, and accept the question that it shows.
4. Run the command below, unplug the phone and connect as above.

```bash
$adb -d tcpip 5555
```

## 3. Back Up the Save

Close the game on the phone first.

```bash
[ ! -e .shots/save-backup.cfg ] && $adb -s $phone exec-out run-as $app cat files/chuckaway.cfg > .shots/save-backup.cfg; cat .shots/save-backup.cfg
```

The backup goes in `.shots/`, which Git ignores. An older backup is never replaced, so move that one away first.

| You see | What to do |
| :--- | :--- |
| Lines such as `stars=` and `heard=` | Carry on |
| An error, and the app is new to this phone | There is no save to lose. Delete the backup file, and skip step 5 |
| An error, and the app is already on the phone | Stop. Delete the backup file and find out why first |

## 4. Install It

`adb` is a Windows program, so it needs the app in a Windows folder.

```bash
cp build/chuckaway-ship.apk /mnt/c/code/tools/ship.apk
```

```bash
$adb -s $phone install -r 'C:\code\tools\ship.apk'
```

`-r` updates the app and keeps its save.

> [!WARNING]
> Never uninstall the app to get past an error. That deletes the save.

## 5. Check the Save

```bash
$adb -s $phone exec-out run-as $app cat files/chuckaway.cfg | cmp - .shots/save-backup.cfg && echo "The save is the same"
```

Then give the backup a name with the date, so that the next one has room.

### Put a backup back

This replaces the save on the phone. Close the game first.

```bash
$adb -s $phone shell "run-as $app sh -c 'cat > files/chuckaway.cfg'" < .shots/save-backup.cfg
```

## 6. Try It

These only show up on a real phone:

| Check | Looks right when |
| :--- | :--- |
| 📷 Camera hole | No button or card sits under it on the title, ship, pile and menus |
| 🎵 Music | It stops when you leave the app and carries on when you come back |
| 📳 Vibration | The phone buzzes on a big blast, and not when **Vibration** is off in the settings |
| ◀️ Back button | It closes one thing at a time |
| ⚡ Speed | Nothing stutters during a blast or when a screen changes |

## Check the Speed

Play a few turns with this running. Press `Ctrl+C` to stop it.

```bash
$adb -s $phone logcat -s godot | grep --line-buffered fps=
```

| Number | Means | Aim for |
| :--- | :--- | :--- |
| `fps` | The slowest second of that turn, in frames per second | 58 or more. The limit is 60 |
| `slowest_ms` | The longest wait for one frame, in thousandths of a second | Lower is better. No target is set |
