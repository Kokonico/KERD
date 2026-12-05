 # KERDL
> Kinetic Energy Redirection Device Launcher
```
We did everything hoorary -K 12/4

I have left my footprint and the shaders are kinda tuff -R 12/4
				/\ "foot" 🤤 -S 12/4
				
S if we're getting disqualified thats on you entirely :sob: -K 12/4
```

## Web export for itch.io

With Godot's Web export templates and the `brotli` command installed, build the upload ZIP from the project directory.

```sh
python3 tools/export_web.py ../KERDL-web.zip
```

The Web preset uses smaller model textures and a compressed menu background. Upload the ZIP as an HTML game on itch.io, where the `.pck.br` file is served with Brotli encoding.

For a static site such as GitHub Pages, use `--plain` and extract the ZIP into the game folder. This option uses a standard `.pck` and works without the `brotli` command.

```sh
python3 tools/export_web.py --plain ../KERDL-web-static.zip
```

The Web build defaults to 100% 3D render scale. Render Scale and Local Shadows are available in Graphics settings.


## Try It

Try it [here!]([https://kknc.itch.io/kerdl)

Tweak settings if theres lag, especially depending on what device you have.
