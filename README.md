# RK3326_Projector

Analysis and cleanup of a cheap "HY300-style" Android projector built on the **Rockchip RK3326** with **TXCZ firmware** (Android 12L, `rk3326_sgo`), which comes with preinstalled adware, a hidden residential-proxy app and a remote app installer.

**[English](#english)** · **[Español](#español)**

> ⚠️ Use at your own risk. Everything here was tested on **one** unit. The scripts only read data or disable apps (reversible), except where clearly stated. No firmware is flashed.

---

## English

### 1. Is this your device?

In **Settings > About** you should see something like:

| Field | Value on our unit |
|---|---|
| Model | `RK3326_Projector` |
| Android TV OS | 12.0 (build `rk3326_sgo-userdebug 12 SQ3A.220705.003.A1`) |
| Build number | `eng.20250724.142445` |
| Kernel | `4.19.232 #1795 Thu Jul 24 … 2025` |
| RAM / ROM | 1 GB / 8 GB |
| Firmware vendor | TXCZ (`ro.txcz.model = rk3326-V12_PaoTong`) |

If your projector uses an **Allwinner H713/H726** chip instead, this repo does **not** apply. Do not flash Allwinner firmware on a Rockchip board (or vice versa): it can brick it.

### 2. What we found

| Component | What it is | What we did |
|---|---|---|
| `com.rockchip.itvbox` | Fake "IPTV" app with no UI. It's the residential proxy described by other researchers. Installed silently. | **Uninstalled** |
| `com.shzhtxcz.txbox` ("Xbox") | TXCZ remote installer. Talks to `oldapi.shzhtxcz.com` (`/seo/ad/serialIsCheck`, serial registration and ads) and silently installs apps when Wi-Fi is connected. | **Disabled** |
| `com.sszztxr.oott` (`txcz_ota`) | TXCZ OTA updater, starts on boot. | **Disabled** |
| `com.aispeech.tvui` | Chinese voice assistant installed by `txbox`. Contains ad SDKs and talks to `adv.speed25.top:6789`. | **Uninstalled** |
| `com.shzhtxcz.txcz.test`, `com.rockchip.devicetest` | Factory test apps. | **Disabled** |
| `com.shzhtxcz.txbox.launcher` | TXCZ home screen (`sensorsdata` analytics). | Replaced with Projectivy and disabled |
| `com.android.tv.settings` | It is really `TxczSetting.apk` (keystone, autofocus, projection mode…). No hard-coded servers found. | **Kept** (needed) |
| `daemon12138` / hidden root toolkit in `/data/adb` | Reported on other HY300 units. | **Not present** on ours |

Other notes:
- Firmware is **`userdebug`**: `adb root` works out of the box once ADB is enabled. **ADB over network has no authentication**, so anyone on your LAN gets root while it's on.
- **SELinux is permissive** and the security patch is from **July 2022**.
- `/system` changes "reverting" on reboot is simply **dm-verity** (`veritymode=enforcing`), not hidden malware.
- `preinstall.sh` only installs the bundled apps (YouTube, Netflix) on first boot.
- The Play Store is genuine (Google signature `F0:FD:6C:5B…`), even though the file is called `Tubesky.apk`.

### 3. Requirements

- A Windows PC with [Android Platform-Tools](https://developer.android.com/tools/releases/platform-tools) (e.g. in `C:\tools\platform-tools`). Linux works for `diagnostico_proyector.sh`.
- Projector and PC on the same network (temporarily).
- A USB mouse (or a phone app acting as a Bluetooth mouse) to navigate hidden menus.

Copy the `scripts/*.bat` files into the `platform-tools` folder. All scripts ask for the projector's IP (or take it as the first argument).

### 4. Enable ADB (hidden menu)

1. Install **Activity Launcher** (from Play or a USB stick, FAT32).
2. Open it with a mouse, search for `com.android.tv.set` and open **Developer options** (`…system.development.DevelopmentActivity`).
3. Under **Debugging**, enable **USB debugging** and **Internet Adb** (opens TCP port 5555). If *Internet Adb* is greyed out, make sure the projector is on Wi-Fi.
4. On the PC: `adb connect <IP>:5555`. No authorization prompt appears: that's expected (and insecure).

### 5. Diagnose → clean → verify

| Step | Script | Changes anything? |
|---|---|---|
| Basic report (packages, RAM, processes) | `diagnostico_proyector.bat` | No |
| Inspect suspicious apps, permissions, connections | `inspeccion_proyector.bat` | No |
| Full root dump (all partitions + boot area, SHA-256 verified) | `volcado_root.bat` | No (read only) |
| Disable bloat/malware (menu, with undo) | `limpieza_proyector.bat` | Yes, reversible |
| Install Projectivy, set as home, faster menus (menu, with undo) | `mejoras_proyector.bat` | Yes, reversible |
| Save a clean baseline and check for changes later | `verificar_proyector.bat` | Only re-disables/uninstalls what changed, after asking |

Extra manual commands we used:

```
adb -s <IP>:5555 shell pm uninstall --user 0 com.rockchip.itvbox
adb -s <IP>:5555 shell pm uninstall --user 0 com.aispeech.tvui
adb -s <IP>:5555 shell pm disable-user --user 0 com.shzhtxcz.txbox.launcher
```

Everything done with `disable-user` / `uninstall --user 0` is undone by a **factory reset**.

### 6. Picture and projection mode

**Gamma / brightness** (the stock values live in `/system/bin/testgammatx.sh`; changes last until reboot):

```
adb -s <IP>:5555 shell testgamma --wb_r 1.0 --wb_g 1.0 --wb_b 1.0 --contrast 58 --brightness 50 --saturation 80 --hue 45 --target_gamma 1.8 --native_gamma 3
```

Lower `target_gamma` (1.8 or 1.6) brightens shadows; `wb_* 1.0` gives a neutral white.

**Ceiling mount / 180° rotation.** The `persist.sys.isflip.*`, `mirror_*` and `hwrotation*` properties **did not work** on our unit. The TXCZ settings app applies it through its *install mode* ("handstand" = ceiling), in a screen that can only be launched as root:

```
adb -s <IP>:5555 root
adb connect <IP>:5555
adb -s <IP>:5555 shell am start -n com.android.tv.settings/com.shzhtxcz.txbox.activity.ProjectorActivity
```

Then change the projection/install mode with left/right to the **ceiling** option. (Found by reading the app code; not yet confirmed on our unit.)

### 7. Close it down

1. Turn off **Internet Adb** and **USB debugging**.
2. Forget the Wi-Fi on the projector and **change your Wi-Fi password** (the firmware could read it).
3. Safest use: **no Wi-Fi at all**, content over HDMI (phone with USB-C video out, console, Chromecast/Fire TV).
4. If you want apps: put it on an **isolated guest network** and run `verificar_proyector.bat` now and then.

### 8. Credits and related work

- [BruBread/Hy300-Root](https://github.com/BruBread/Hy300-Root): root method and malware findings on another HY300 unit.
- [KRM260/hy300-rk3326-toolkit](https://github.com/KRM260/hy300-rk3326-toolkit): debloat toolkit for the same board.
- [lquero95/hy300-projector-cleantv](https://github.com/lquero95/hy300-projector-cleantv): how to reach the hidden developer options.
- XLab's report on **GreedyRat** (`daemon12138`) and residential-proxy TV boxes.

---

## Español

### 1. ¿Es tu proyector?

En **Ajustes > Acerca de** deberías ver algo parecido a esto:

| Campo | Valor en nuestra unidad |
|---|---|
| Modelo | `RK3326_Projector` |
| Android TV OS | 12.0 (compilación `rk3326_sgo-userdebug 12 SQ3A.220705.003.A1`) |
| Número de versión | `eng.20250724.142445` |
| Kernel | `4.19.232 #1795 Thu Jul 24 … 2025` |
| RAM / ROM | 1 GB / 8 GB |
| Fabricante del firmware | TXCZ (`ro.txcz.model = rk3326-V12_PaoTong`) |

Si tu proyector lleva un chip **Allwinner H713/H726**, este repositorio **no** sirve. No flashees firmware de Allwinner en una placa Rockchip (ni al revés): puedes dejarla inservible.

### 2. Qué encontramos

| Componente | Qué es | Qué hicimos |
|---|---|---|
| `com.rockchip.itvbox` | Falsa app de "IPTV" sin pantallas. Es el proxy residencial descrito por otros investigadores. Se instala sin avisar. | **Desinstalado** |
| `com.shzhtxcz.txbox` ("Xbox") | Instalador remoto de TXCZ. Habla con `oldapi.shzhtxcz.com` (`/seo/ad/serialIsCheck`, registro del número de serie y publicidad) e instala apps sin avisar cuando hay wifi. | **Desactivado** |
| `com.sszztxr.oott` (`txcz_ota`) | Actualizador OTA de TXCZ, arranca con el sistema. | **Desactivado** |
| `com.aispeech.tvui` | Asistente de voz chino instalado por `txbox`. Trae SDK de anuncios y habla con `adv.speed25.top:6789`. | **Desinstalado** |
| `com.shzhtxcz.txcz.test`, `com.rockchip.devicetest` | Apps de prueba de fábrica. | **Desactivadas** |
| `com.shzhtxcz.txbox.launcher` | Escritorio de TXCZ (analítica `sensorsdata`). | Sustituido por Projectivy y desactivado |
| `com.android.tv.settings` | En realidad es `TxczSetting.apk` (keystone, enfoque, modo de proyección…). No contiene servidores. | **Se queda** (necesario) |
| `daemon12138` / kit root oculto en `/data/adb` | Encontrado en otras unidades HY300. | **No está** en la nuestra |

Otras notas:
- El firmware es **`userdebug`**: `adb root` funciona en cuanto se activa ADB. **El ADB por red no pide autorización**, así que mientras está activo cualquiera de tu red tiene root.
- **SELinux está en modo permisivo** y el parche de seguridad es de **julio de 2022**.
- Que los cambios en `/system` "se deshagan" al reiniciar es simplemente **dm-verity** (`veritymode=enforcing`), no un malware oculto.
- `preinstall.sh` solo instala las apps incluidas (YouTube, Netflix) en el primer arranque.
- La Play Store es la auténtica (firma de Google `F0:FD:6C:5B…`), aunque el archivo se llame `Tubesky.apk`.

### 3. Requisitos

- Un PC con Windows y [Android Platform-Tools](https://developer.android.com/tools/releases/platform-tools) (por ejemplo, en `C:\tools\platform-tools`). En Linux funciona `diagnostico_proyector.sh`.
- Proyector y PC en la misma red (temporalmente).
- Un ratón USB (o una app del móvil que haga de ratón Bluetooth) para moverte por los menús ocultos.

Copia los `scripts/*.bat` en la carpeta `platform-tools`. Todos piden la IP del proyector (o la reciben como primer argumento).

### 4. Activar ADB (menú oculto)

1. Instala **Activity Launcher** (desde Play o con un pendrive en FAT32).
2. Ábrelo con el ratón, busca `com.android.tv.set` y abre **Opciones para desarrolladores** (`…system.development.DevelopmentActivity`).
3. En **Depuración**, activa **Depuración por USB** e **Internet Adb** (abre el puerto TCP 5555). Si *Internet Adb* sale en gris, comprueba que el proyector está en la wifi.
4. En el PC: `adb connect <IP>:5555`. No aparece ninguna petición de autorización: es lo esperado (e inseguro).

### 5. Diagnosticar → limpiar → verificar

| Paso | Script | ¿Cambia algo? |
|---|---|---|
| Informe básico (paquetes, RAM, procesos) | `diagnostico_proyector.bat` | No |
| Inspeccionar apps sospechosas, permisos y conexiones | `inspeccion_proyector.bat` | No |
| Volcado completo con root (todas las particiones y zona de arranque, verificado con SHA-256) | `volcado_root.bat` | No (solo lectura) |
| Desactivar el malware y lo que sobra (menú, con deshacer) | `limpieza_proyector.bat` | Sí, reversible |
| Instalar Projectivy, ponerlo de inicio, menús más rápidos (menú, con deshacer) | `mejoras_proyector.bat` | Sí, reversible |
| Guardar el estado limpio y comprobar cambios más adelante | `verificar_proyector.bat` | Solo vuelve a desactivar o quita lo que haya cambiado, preguntando antes |

Comandos manuales que usamos además:

```
adb -s <IP>:5555 shell pm uninstall --user 0 com.rockchip.itvbox
adb -s <IP>:5555 shell pm uninstall --user 0 com.aispeech.tvui
adb -s <IP>:5555 shell pm disable-user --user 0 com.shzhtxcz.txbox.launcher
```

Todo lo hecho con `disable-user` / `uninstall --user 0` se deshace con un **restablecimiento de fábrica**.

### 6. Imagen y modo de proyección

**Gamma y brillo** (los valores de fábrica están en `/system/bin/testgammatx.sh`; los cambios duran hasta reiniciar):

```
adb -s <IP>:5555 shell testgamma --wb_r 1.0 --wb_g 1.0 --wb_b 1.0 --contrast 58 --brightness 50 --saturation 80 --hue 45 --target_gamma 1.8 --native_gamma 3
```

Bajar `target_gamma` (1.8 o 1.6) aclara las sombras; con `wb_* 1.0` el blanco queda neutro.

**Montaje en techo / giro de 180°.** Las propiedades `persist.sys.isflip.*`, `mirror_*` y `hwrotation*` **no funcionaron** en nuestra unidad. La app de ajustes de TXCZ lo aplica con su *modo de instalación* ("handstand" = techo), en una pantalla que solo se puede abrir como root:

```
adb -s <IP>:5555 root
adb connect <IP>:5555
adb -s <IP>:5555 shell am start -n com.android.tv.settings/com.shzhtxcz.txbox.activity.ProjectorActivity
```

Después, cambia el modo de proyección o instalación con izquierda/derecha hasta la opción de **techo**. (Lo encontramos leyendo el código de la app; aún sin confirmar en nuestra unidad.)

### 7. Cerrarlo todo

1. Apaga **Internet Adb** y **Depuración por USB**.
2. Olvida la wifi en el proyector y **cambia la contraseña de tu wifi** (el firmware podía leerla).
3. Uso más seguro: **sin wifi**, con el contenido por HDMI (móvil con salida de vídeo USB-C, consola, Chromecast o Fire TV).
4. Si quieres usar apps: ponlo en una **red de invitados aislada** y pasa `verificar_proyector.bat` de vez en cuando.

### 8. Créditos y trabajos relacionados

- [BruBread/Hy300-Root](https://github.com/BruBread/Hy300-Root): método de root y análisis del malware en otra unidad HY300.
- [KRM260/hy300-rk3326-toolkit](https://github.com/KRM260/hy300-rk3326-toolkit): kit de limpieza para la misma placa.
- [lquero95/hy300-projector-cleantv](https://github.com/lquero95/hy300-projector-cleantv): cómo llegar a las opciones de desarrollador ocultas.
- Informe de XLab sobre **GreedyRat** (`daemon12138`) y las TV box con proxy residencial.
