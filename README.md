# MangaPad

A manga and comics reader for the **iPad 2 and other old iPads stuck on iOS 9**. It needs a jailbroken iPad.

![The upload page, opened in a PC's browser](docs/upload-page.png)

## What it does

- **Unified manga search:** search MangaDex, MangaFire, Mangago, MangaHere and Demonic Scans from the MangaDex search bar. Results appear together with source labels; MangaDex series keep their native detail, chapter and offline-download features.
- **Browse other manga sources:** open each source individually or use its own search page. Third-party results open in an in-app browser; JavaScript-driven pages remain usable there. Offline downloads and native chapter parsing are currently MangaDex-only.
- **Your own files:** CBZ, ZIP, PDF, and JPG, PNG, GIF, WebP, BMP or TIFF images.
- **Send files from a PC:** the app hosts a small web page. Open it in the PC's browser and drag files or folders in.
- **iCloud Drive:** browse it or import files from it.
- **Reader:** right to left, left to right, vertical scroll, and two pages side by side. Each series remembers its mode.
- **Blank pages:** add one where a scan lost a page, so facing pages match again.
- **Groups:** put files from the same series on one page, by hand or by name.
- **Light, dark gray and black themes**, in English and Portuguese.

## Install

1. Download the `.deb` file from the **Releases** page, or build it as described below.
2. Open it on the iPad with Filza and tap Install.
3. If the icon doesn't appear, respring.

Tested by its owner on an iPad 2 with iOS 9.3.5.

**iCloud shows "Couldn't communicate with a helper application"?** On some iOS 9.3.5 jailbreaks the system file picker crashes.
[FileProviderSandboxFix](https://github.com/Hedge-funds/FileProviderSandboxFix) fixes it.

## Build

On 64-bit Debian or Ubuntu. No Mac is needed. Keep the project in a folder without spaces in its path.

```sh
sudo apt install clang llvm cmake ninja-build autoconf automake libtool make git python3 \
  python3-jsonschema python3-jinja2 pkg-config libssl-dev libplist-dev uuid-dev
tools/setup.sh     # once; downloads and compiles the tools into .toolchain/
./build.sh         # creates out/MangaPad_<version>_iphoneos-arm.deb
```

The version number is `MR_VERSION` in `App/MRCore.h`.

## Test

iOS apps don't run on Linux, so the tests run the app's real code on top of stand-ins for Apple's libraries.
They cover the MangaDex client, downloads, storage, groups, the reader's paging, the PDF shortcut and the upload server.
They don't cover how the screens look or real speed: check those on an iPad.

```sh
# After tools/setup.sh, install the apt/pip prerequisites listed at the top of tools/setup-tests.sh.
tools/setup-tests.sh   # once; builds the GNUstep host runtime and test libraries
Tests/run_all.sh
```

## How it's organized

| Folder or file | What's inside |
|---|---|
| `App/MRHTTP.m` | Networking with curl and mbedTLS, because iOS 9 has no TLS 1.3 and its root certificates are outdated |
| `App/MRMangaDex.m`, `MRDownloader.m` | MangaDex client, downloads and the check for new chapters |
| `App/MRWebSources.m`, `MRSourceUI.m` | Search adapters and in-app browser for other manga sources |
| `App/MRProvider.m`, `MRZip.c`, `MRPDF.m`, `MRPDFScan.m` | Where pages come from: archives, folders, PDFs or the network |
| `App/MRImage.m` | Decodes images straight to the size needed, to fit in 512 MB of RAM |
| `App/MRReader.m` | The reader |
| `App/MRServer.m`, `Res/upload.html` | The web server and page for sending files |
| `App/MRStore.m`, `MRGroups.m` | Library, reading progress, settings and groups |
| `App/MRUI*.m`, `main.m` | The screens |
| `tools/` | Build tools setup |
| `Tests/` | The tests |

## Good to know

- The upload server only runs while its screen is open. It has no password, so anyone on the same Wi-Fi can add or delete files during that time.
- Files live in `/var/mobile/Documents/MangaPad/Manga` on the iPad.
- CBR files and password-protected PDFs don't open.

## Credits

Series, covers and chapters come from [MangaDex](https://mangadex.org) and the scanlation groups named on each chapter.
MangaPad isn't affiliated with MangaDex.

The app includes [curl](https://curl.se), [Mbed TLS](https://github.com/Mbed-TLS/mbedtls),
[libwebp](https://chromium.googlesource.com/webm/libwebp) and [zlib](https://zlib.net).
Their licenses are in [`Res/Licenses.txt`](Res/Licenses.txt).

## License

MangaPad is released under the [MIT License](LICENSE). The libraries it includes keep their own licenses, listed above.
