# Take Pictures

[← Runbook](README.md)

Pictures show what the tests cannot: whether a screen still looks right.

```mermaid
flowchart LR
    A[Take pictures] --> B[Keep them as 'before'] --> C[Make the change] --> D[Take them again] --> E{Same?}
    E -->|Yes, or better| F[Carry on]
    E -->|No| C
```

## Steps

1. **Save this script** as `.shots/pictures.gd`. Git ignores that folder.

   ```gdscript
   extends SceneTree
   ## Saves one picture of each screen in LOOK_AT.

   const LOOK_AT: Dictionary[String, String] = {"title": Curtain.TITLE, "ship": Curtain.SHIP, "pile": Curtain.GAME}


   func _initialize() -> void:
   	_take.call_deferred()


   func _take() -> void:
   	Settings.path = "user://pictures.cfg" # A spare save, so your own is safe.
   	Settings.seen_help = true
   	Game.choose(0)
   	for name: String in LOOK_AT:
   		var phone := SubViewport.new()
   		phone.size = Vector2i(1080, 2340)
   		phone.own_world_3d = true
   		phone.render_target_update_mode = SubViewport.UPDATE_ALWAYS
   		root.add_child(phone)
   		phone.add_child((load(LOOK_AT[name]) as PackedScene).instantiate())
   		await create_timer(6.0).timeout
   		await RenderingServer.frame_post_draw
   		phone.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + name + ".png")
   		phone.free()
   	quit()
   ```

2. **Run it.** It takes about half a minute.

   ```bash
   tools/windows.sh .shots/pictures.gd
   ```

3. **Look in `.shots/windows/`** for `title.png`, `ship.png` and `pile.png`.
4. **Keep the "before" set** by giving the folder another name before you run it again. Delete any older `windows-before` first.

   ```bash
   mv .shots/windows .shots/windows-before
   ```

## Good to Know

| Question | Answer |
| :--- | :--- |
| Can I photograph something else? | Yes. Add the screen to `LOOK_AT`, or press a button in the script before it saves. |
| Will it change my own game? | No. The script uses a spare save file. |
| Can I see the Low graphics level? | Yes. Add `Settings.graphics = Graphics.Level.LOW` near the top. |
| Does it match a phone exactly? | Nearly. It is drawn the same way, but only a phone shows the camera hole and the real speed. |
