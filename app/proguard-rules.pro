# Project-specific R8 rules. Libraries in use (Compose, Room, Navigation 3,
# kotlinx.serialization) ship their own consumer rules.

# ML Kit creates its component registrars by reflection. Its own keep rule does
# not name the constructor, which R8 then removes, crashing the barcode scanner.
-keep class * implements com.google.firebase.components.ComponentRegistrar { <init>(); }
