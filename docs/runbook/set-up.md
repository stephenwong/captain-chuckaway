# Set Up

[← Runbook](README.md)

## How the Two Sides Fit Together

```mermaid
flowchart LR
    subgraph WSL
        A["The real project<br/>edit and commit here"]
        D["build/<br/>.shots/windows/"]
    end
    subgraph Windows
        B["C:\code\captain-chuckaway<br/>only a copy"]
        C["C:\code\tools\godot-4.8<br/>Godot, Java, Android tools"]
    end
    A -->|tools/windows.sh copies| B
    C -->|runs| B
    B -->|phone app and pictures| D
```

## What You Need

| Job | On Windows, in `C:\code\tools\godot-4.8` | In WSL |
| :--- | :--- | :--- |
| Play and test | Godot 4.8 | `rsync`, Python 3 and Git |
| Run the quick checks | | [`uv`](https://docs.astral.sh/uv/), Python 3, Git, `curl` and `unzip` |
| Build the phone app | Java 17, Android tools, export templates and a debug key | |
| Install on a phone | `adb`, which comes with the Android tools | |
| Remake sounds and music | | [`uv`](https://docs.astral.sh/uv/) |
| Remake art with Blender | [`uv`](https://docs.astral.sh/uv/), on the PATH | |
| Remake junk models or buttons, or check the balance | | Godot 4.8 for Linux, on the PATH as `godot`. Junk also needs `uv` |

## Steps

1. **Get the project:** Run these in WSL.

   ```bash
   git clone https://github.com/stephenwong/captain-chuckaway.git
   ```

   ```bash
   cd captain-chuckaway
   ```

2. **Hide your email address:** The project is public, so commit with the private address that GitHub gives you under **Settings → Emails**.

   ```bash
   git config user.email "YOUR-GITHUB-NOREPLY-ADDRESS"
   ```

3. **Add Godot:** Download the standard Windows version of [Godot 4.8](https://godotengine.org/download/archive/) and unzip both `.exe` files into `C:\code\tools\godot-4.8`.
4. **Keep its settings in that folder:** Make an empty file called `_sc_` beside the `.exe` files.
5. **Check it works:** Run `tools/windows.sh`. The first run is slow because it gets every picture and sound ready.

### Extra Steps for Phone Builds

1. **Add the export templates:** In Godot, open **Editor → Manage Export Templates** and download the 4.8 ones.
2. **Add the Android parts:** Put them where this table says.

   | Part | Version | Folder inside `C:\code\tools\godot-4.8` |
   | :--- | :--- | :--- |
   | Java (JDK) | 17 | `android\jdk-17` |
   | Android platform tools | Newest | `android\sdk\platform-tools` |
   | Android build tools | 36.1.0 | `android\sdk\build-tools` |
   | Android platform | 36 | `android\sdk\platforms` |
   | Debug key | | `android\debug.keystore` |

3. **Tell Godot where they are:** Open **Editor → Editor Settings → Export → Android** and fill in the Java, Android and debug key paths. For a key made with the command below, the user is `androiddebugkey` and the password is `android`.

#### Make a debug key, if you have none

Use the key you already have if there is one. Every Android test key uses this same name and password, so they are no secret, but the file itself is.

```bash
cd /mnt/c/code/tools/godot-4.8/android && [ ! -e debug.keystore ] && jdk-17/bin/keytool.exe -genkeypair -keystore debug.keystore -storepass android -keypass android -alias androiddebugkey -keyalg RSA -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
```

> [!WARNING]
> Keep a copy of `debug.keystore`, and never commit it. A phone only accepts an update that is signed with the same key as the app it already has.
