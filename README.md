# openmtbmap / openvelomap Garmin image builder

Build a Garmin `gmapsupp.img` from an OpenMTBMap or OpenVeloMap download
(`mtb*.exe` / `velo*.exe`). The script extracts the archive, applies the
selected TYP style, fixes the family ID, builds the address search index and
writes the result next to the input file (or into `-o <dir>`).

A prebuilt container is published as
`ghcr.io/fhausmann/openmtbmap_openvelomap_linux`.

## Requirements

- `bash`
- `7z` (Debian/Ubuntu: `p7zip-full`)
- `mkgmap` with Java, or `wine` with `gmt`

The Docker image bundles mkgmap, Java and gmt, so these are only needed for a
native install.

## Usage

```sh
./create_omtb_garmin_img.sh -m /path/to/mkgmap.jar mtb_alps.exe clas
```

The Docker entrypoint already points at the bundled mkgmap:

```sh
docker run --rm -v "$PWD:/data" \
  ghcr.io/fhausmann/openmtbmap_openvelomap_linux:latest \
  /data/mtb_alps.exe clas
```

To avoid root-owned output on the host, run with your own UID/GID:

```sh
docker run --rm --user "$(id -u):$(id -g)" -v "$PWD:/data" \
  ghcr.io/fhausmann/openmtbmap_openvelomap_linux:latest \
  /data/mtb_alps.exe clas
```

### Options

```
-g <path/to/gmt>          use a specific gmt executable
-m <path/to/mkgmap.jar>   use a specific mkgmap.jar
-o <path/to/outputdir>    write the image (and temporary files) here
-V, --version             print the version and exit
-h, --help                show help and exit
```

Set `MKGMAP_XMX` to override mkgmap's Java heap size (for example
`MKGMAP_XMX=5G`).

### TYP styles

- OpenMTBMap: `clas`, `thin`, `wide`, `hike`, `easy`
- OpenVeloMap: `velo`, `velw`, `race`

You can also pass the path to your own `.TYP` file.

The original wiki-style documentation is kept in
[README.mediawiki](README.mediawiki).

## Building the image

```sh
docker build -t omtb .
docker run --rm omtb --help
```

The mkgmap version is configurable with `--build-arg MKGMAP_VERSION=r4924`.
For reproducible builds, also supply download checksums:

```sh
docker build \
  --build-arg GMT_SHA256=<sha256> \
  --build-arg MKGMAP_SHA256=<sha256> \
  -t omtb .
```

## Attribution

This repository is a fork of the original openmtbmap/openvelomap Garmin image
script created by Bernhard Tittelbach `<xro@realraum.at>` in 2012. The original
copyright notice is kept in `create_omtb_garmin_img.sh`.

Changes made in this fork include the port from zsh to bash, hardened error
handling and cleanup, Docker/container packaging, CI workflows and
documentation.

Third-party components bundled in the container (mkgmap, gmt and the Alpine
packages) keep their own licenses; see their respective upstream projects.

## License

All original and modified source in this repository is distributed under the
Creative Commons Attribution-ShareAlike 3.0 Unported License (CC BY-SA 3.0).
See [LICENSE](LICENSE) for the full text or
<https://creativecommons.org/licenses/by-sa/3.0/>.
