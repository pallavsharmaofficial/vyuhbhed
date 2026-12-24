package `in`.vickysolutions.vyuhbhed

import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity, not FlutterActivity: local_auth needs a fragment
// host to show the system prompt. With the plain activity the app lock in
// Settings always reported that the phone does not support it.
class MainActivity : FlutterFragmentActivity()
