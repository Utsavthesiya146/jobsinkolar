# Keep Android WebKit CookieManager and JavaScript bridge intact
-keepattributes *Annotation*
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}
