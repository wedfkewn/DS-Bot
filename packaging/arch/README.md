# DS Bot Swarm for Arch Linux

The package name is `ds-bot-swarm-bin` and the target is x86_64. The desktop launcher and `dsbot` command start the packaged app with Arch managing its updates. Install the optional swarm plugin in the app's own DSH profile using the pinned revision in the [swarm setup](../../docs/plans/2026-12-02-group-swarm.md).

On an x86_64 Linux build host, run `bash packaging/arch/build.sh 1`. This produces a prebuilt archive, SHA-256 checksum and PKGBUILD in `app/dist-pack/arch`. On Arch, run `makepkg --printsrcinfo > .SRCINFO` and `makepkg -si` in that directory. Keep the prebuilt archive beside the PKGBUILD for a local build.

A push to `feat/arch-swarm-bin` builds the desktop and validates the Arch package. Push a matching release tag, such as `v0.4.3-arch.1`, to build and publish the verified archive and packaging files to this fork's GitHub Releases. Upload the PKGBUILD and .SRCINFO to the AUR after the source URL is live. AUR users can then run `yay -S ds-bot-swarm-bin`.
