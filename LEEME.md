# Lucky Pickaxe (Godot 4.6.3)

- Al subir cambios a `main`, GitHub Actions arma el **AAB** para Google Play y un **APK** de prueba (sin firmar) en la pestaña Actions → Artifacts.
- La firma se hace aparte con la llave del juego (no está en este repositorio).
- Versión de Play: preset "Android Play AAB" (característica `play`): gratis hasta la factura 5, compra `juego_completo` dentro del juego (scripts/store.gd).
- Itch.io y Windows siguen con los presets "Windows" y "Windows Demo".
