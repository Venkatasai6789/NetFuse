# Keep Pigeon generated bridge classes & BouncyCastle lightweight crypto providers (Prompt 20 Task 7)
-keep class com.netfuse.netfuse.bridge.** { *; }
-keep class org.bouncycastle.crypto.** { *; }
-keep class torrentengine.** { *; }
-keep class go.** { *; }
-keep interface torrentengine.SocketBinder { *; }
-keep interface torrentengine.EventListener { *; }
-dontwarn org.bouncycastle.**
