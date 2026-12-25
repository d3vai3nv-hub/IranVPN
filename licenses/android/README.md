# Open source parts of IranVPN for Android

The app starts these programs as separate processes. They are the Android arm64
builds of their projects, unmodified. Only the files were renamed. The same
files are in the app under `assets/licenses`.

- `libneta.so`: Xray-core v26.12.22, fork https://github.com/patterniha/Xray-core. MPL-2.0: `net-a.LICENSE.txt`. Libraries: `Xray-core-THIRD-PARTY-NOTICES.txt`.
- `libnetb.so`: sing-box v1.14.4. GPL-3.0-or-later: `net-b.LICENSE.txt`, full text in `GPL-3.0.txt`. Source: https://github.com/SagerNet/sing-box/tree/v1.14.4. Libraries: `sing-box-THIRD-PARTY-NOTICES.txt`.
- `libnetc.so`: Aether v2.5.4. AGPL-3.0: `aether-LICENSE.txt`. Source: https://github.com/patterniha/Aether/tree/v2.5.4. Libraries: `THIRD-PARTY-NOTICES.txt`.
- `libnetd.so`: psiphon-tunnel-core, from the same Aether package. GPL-3.0: `psiphon-tunnel-core-LICENSE.txt`. Source: https://github.com/Psiphon-Labs/psiphon-tunnel-core.
- `libnetddat.so`: the public server list of Psiphon. It is data, not a program.
- `liblyrebird.so`: lyrebird of the Tor Project, from the same Aether package: `lyrebird-LICENSE.txt`. Source: https://gitlab.torproject.org/tpo/anti-censorship/pluggable-transports/lyrebird.
- Inside the app itself: Flutter (`Flutter-NOTICES.txt`), Go (`Go-LICENSE.txt`), go-yaml (`yaml-LICENSE.txt`, `yaml-NOTICE.txt`) and the font Vazirmatn (`Vazirmatn-OFL.txt`).
- Android libraries, all Apache-2.0 (`Apache-2.0.txt`), unmodified:
  - androidx.activity: activity 1.8.1
  - androidx.annotation: annotation 1.8.1
  - androidx.annotation: annotation-experimental 1.4.0
  - androidx.annotation: annotation-jvm 1.8.1
  - androidx.arch.core: core-common 2.2.0
  - androidx.arch.core: core-runtime 2.2.0
  - androidx.collection: collection 1.1.0
  - androidx.concurrent: concurrent-futures 1.1.0
  - androidx.core: core 1.13.1
  - androidx.core: core-ktx 1.2.0
  - androidx.customview: customview 1.0.0
  - androidx.exifinterface: exifinterface 1.4.1
  - androidx.fragment: fragment 1.7.1
  - androidx.interpolator: interpolator 1.0.0
  - androidx.lifecycle: lifecycle-common 2.7.0
  - androidx.lifecycle: lifecycle-common-java8 2.7.0
  - androidx.lifecycle: lifecycle-livedata 2.0.0
  - androidx.lifecycle: lifecycle-livedata-core 2.6.1
  - androidx.lifecycle: lifecycle-process 2.7.0
  - androidx.lifecycle: lifecycle-runtime 2.7.0
  - androidx.lifecycle: lifecycle-viewmodel 2.6.1
  - androidx.lifecycle: lifecycle-viewmodel-savedstate 2.6.1
  - androidx.loader: loader 1.0.0
  - androidx.profileinstaller: profileinstaller 1.3.1
  - androidx.savedstate: savedstate 1.2.1
  - androidx.startup: startup-runtime 1.1.1
  - androidx.tracing: tracing 1.2.0
  - androidx.versionedparcelable: versionedparcelable 1.1.1
  - androidx.viewpager: viewpager 1.0.0
  - androidx.window: window 1.2.0
  - androidx.window: window-java 1.2.0
  - androidx.window.extensions.core: core 1.0.0
  - com.getkeepsafe.relinker: relinker 1.4.5
  - com.google.guava: listenablefuture 1.0
  - org.jetbrains: annotations 23.0.0
  - org.jetbrains.kotlin: kotlin-stdlib 1.8.22
  - org.jetbrains.kotlin: kotlin-stdlib-common 1.8.22
  - org.jetbrains.kotlin: kotlin-stdlib-jdk7 1.8.20
  - org.jetbrains.kotlin: kotlin-stdlib-jdk8 1.8.20
  - org.jetbrains.kotlinx: kotlinx-coroutines-android 1.7.1
  - org.jetbrains.kotlinx: kotlinx-coroutines-core-jvm 1.7.1
  - org.jspecify: jspecify 1.0.0
