# Open source parts and their licences

IranVPN starts these programs as separate processes. Their licences require this file.

- `engines/net-a.exe`: Xray-core, fork https://github.com/patterniha/Xray-core, commit `9af0f0c` (26.12.22), unmodified. MPL-2.0: `net-a.LICENSE.txt`. The source code is at that address. Libraries: `Xray-core-THIRD-PARTY-NOTICES.txt`.
- `engines/net-b.exe`: sing-box v1.14.4, unmodified. GPL-3.0-or-later: `net-b.LICENSE.txt`, full text in `GPL-3.0.txt`. Built with the tags `with_quic,with_utls,with_clash_api,with_gvisor`. Source: https://github.com/SagerNet/sing-box/tree/v1.14.4. It contains gVisor (Apache-2.0, https://github.com/google/gvisor) and the signed `wintun.dll` of WireGuard LLC (https://www.wintun.net, prebuilt binaries licence, `wintun-LICENSE.txt`). Libraries: `sing-box-THIRD-PARTY-NOTICES.txt`.
- `engines/net-c.exe`: Aether 2.5.4, **modified and built by this project** in December 2026. AGPL-3.0: `engines/` in this folder. Source: https://github.com/patterniha/Aether, commit `84b2eb3c1a7d`, plus `net-c-windows.patch` in this folder (built with `Build-Aether.sh`), with the crate saturating-time 0.4.0 unpacked to `vendor-fix/saturating-time`. The change makes Tor work on Windows. The original project is https://github.com/CluvexStudio/Aether; it did not make this build.
- `engines/pt/net-d.exe`: psiphon-tunnel-core, unmodified. GPL-3.0: `engines/` in this folder. Source: https://github.com/Psiphon-Labs/psiphon-tunnel-core, commit `83aa73b9b982`
- `engines/pt/net-d.dat`: the public server list of Psiphon, signature checked.
- `engines/pt/lyrebird.exe`: of the Tor Project, unmodified. `engines/` in this folder. Source: https://gitlab.torproject.org/tpo/anti-censorship/pluggable-transports/lyrebird, commit `fc105a03c0e0`
- Libraries inside the program itself: Flutter (`Flutter-NOTICES.txt`), Go (`Go-LICENSE.txt`), go-yaml (`yaml-LICENSE.txt`, `yaml-NOTICE.txt`).
- The font Vazirmatn: `Vazirmatn-OFL.txt`.

The files `net-a` to `net-d` were only renamed, apart from the change to `net-c` named above.
