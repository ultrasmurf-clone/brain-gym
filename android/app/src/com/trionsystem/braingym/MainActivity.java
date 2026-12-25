package com.trionsystem.braingym;

import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.speech.tts.TextToSpeech;
import android.speech.tts.Voice;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.webkit.JavascriptInterface;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Toast;
import android.window.OnBackInvokedDispatcher;

import java.util.Locale;

public class MainActivity extends Activity {
    private static final String HOME_URL = "file:///android_asset/index.html";
    private WebView web;
    private TextToSpeech speech;
    private volatile boolean speechReady;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        createSpeech();
        createWebView();

        // Android 13+ routes back through the dispatcher; onBackPressed is not called.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            getOnBackInvokedDispatcher().registerOnBackInvokedCallback(
                    OnBackInvokedDispatcher.PRIORITY_DEFAULT, this::handleBack);
        }
    }

    /** WebView has no speech of its own, so Names & Faces borrows the phone's voice. */
    private void createSpeech() {
        speech = new TextToSpeech(this, status -> {
            TextToSpeech engine = speech;
            if (status != TextToSpeech.SUCCESS || engine == null) return;
            try {
                if (engine.setLanguage(Locale.US) < TextToSpeech.LANG_AVAILABLE) return;
                Voice current = engine.getVoice();
                if (current != null && current.isNetworkConnectionRequired()) return;
                engine.setSpeechRate(0.95f);
                speechReady = true;
            } catch (RuntimeException error) {
                speechReady = false; // The page falls back to showing the name.
            }
        });
    }

    /** The only calls the page can make into the app: speak, stop, and "can you speak?". */
    private final class VoiceBridge {
        @JavascriptInterface
        public boolean ready() {
            return speechReady;
        }

        @JavascriptInterface
        public boolean say(String text, float pitch) {
            TextToSpeech engine = speech;
            if (!speechReady || engine == null || text == null || text.length() > 200) return false;
            engine.setPitch(Math.max(0.5f, Math.min(2f, pitch)));
            return engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "name") == TextToSpeech.SUCCESS;
        }

        @JavascriptInterface
        public void hush() {
            TextToSpeech engine = speech;
            if (engine != null) engine.stop();
        }
    }

    @SuppressWarnings("deprecation")
    private void createWebView() {
        WebView nextWeb = new WebView(this);
        web = nextWeb;
        WebSettings settings = nextWeb.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setDomStorageEnabled(true); // localStorage keeps scores on-device.

        // android_asset remains readable even when general file/content access is off.
        settings.setAllowFileAccess(false);
        settings.setAllowContentAccess(false);
        settings.setAllowFileAccessFromFileURLs(false);
        settings.setAllowUniversalAccessFromFileURLs(false);
        settings.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        settings.setBlockNetworkLoads(true);
        settings.setSupportMultipleWindows(false);
        settings.setJavaScriptCanOpenWindowsAutomatically(false);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            settings.setSafeBrowsingEnabled(true);
        }

        // Only the bundled page is ever loaded here; every other address is blocked below.
        nextWeb.addJavascriptInterface(new VoiceBridge(), "AndroidVoice");

        nextWeb.setBackgroundColor(Color.parseColor("#0f1220"));
        nextWeb.setOverScrollMode(View.OVER_SCROLL_NEVER);
        nextWeb.setVerticalScrollBarEnabled(false);
        if (Build.VERSION.SDK_INT >= 35) {
            nextWeb.setOnApplyWindowInsetsListener((view, windowInsets) -> {
                // Edge-to-edge is enforced for target 35+ on Android 15+. Keep the
                // WebView background full-bleed while its content avoids bars/cutouts/IME.
                android.graphics.Insets safe = windowInsets.getInsets(
                        WindowInsets.Type.systemBars()
                                | WindowInsets.Type.displayCutout()
                                | WindowInsets.Type.ime());
                view.setPadding(safe.left, safe.top, safe.right, safe.bottom);
                return windowInsets;
            });
        }
        nextWeb.setWebViewClient(new WebViewClient() {
            @Override
            public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                if (!request.isForMainFrame()) return true;
                Uri url = request.getUrl();
                String scheme = url.getScheme();
                if (HOME_URL.equals(url.toString())) return false;

                // Science citations open in the real browser; every other navigation is blocked.
                if ("http".equals(scheme) || "https".equals(scheme)) {
                    openExternal(url);
                }
                return true;
            }

            @Override
            public boolean onRenderProcessGone(WebView view, RenderProcessGoneDetail detail) {
                if (view != web) return false;
                if (view.getParent() instanceof ViewGroup) {
                    ((ViewGroup) view.getParent()).removeView(view);
                }
                view.destroy();
                web = null;
                createWebView();
                Toast.makeText(MainActivity.this,
                        "Brain Gym recovered and returned to the menu.", Toast.LENGTH_SHORT).show();
                return true;
            }
        });

        setContentView(nextWeb);
        if (Build.VERSION.SDK_INT >= 35) {
            nextWeb.requestApplyInsets();
        }
        nextWeb.loadUrl(HOME_URL);
    }

    private void openExternal(Uri url) {
        Intent intent = new Intent(Intent.ACTION_VIEW, url);
        intent.addCategory(Intent.CATEGORY_BROWSABLE);
        try {
            startActivity(intent);
        } catch (ActivityNotFoundException error) {
            Toast.makeText(this, "No browser is available for this link.", Toast.LENGTH_SHORT).show();
        }
    }

    /** Back leaves the current drill first; only exits from the menu. */
    private void handleBack() {
        if (web == null) {
            finish();
            return;
        }
        web.evaluateJavascript(
                "(window.androidBack && window.androidBack()) === true",
                value -> { if (!"true".equals(value)) finish(); });
    }

    private void notifyPage(String state) {
        if (web != null) {
            web.evaluateJavascript(
                    "window.androidLifecycle && window.androidLifecycle('" + state + "')", null);
        }
    }

    @Override
    protected void onPause() {
        notifyPage("pause");
        if (web != null) web.onPause();
        super.onPause();
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (web != null) {
            web.onResume();
            notifyPage("resume");
        }
    }

    @Override
    protected void onDestroy() {
        speechReady = false;
        if (speech != null) {
            speech.shutdown();
            speech = null;
        }
        if (web != null) {
            if (web.getParent() instanceof ViewGroup) {
                ((ViewGroup) web.getParent()).removeView(web);
            }
            web.stopLoading();
            web.loadUrl("about:blank");
            web.setWebViewClient(null);
            web.removeAllViews();
            web.destroy();
            web = null;
        }
        super.onDestroy();
    }

    @Override
    @SuppressWarnings("deprecation")
    public void onBackPressed() {
        handleBack();
    }
}
