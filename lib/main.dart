import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BetterInsta',
      theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.deepPurple)),
      home: const HomePage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

WebViewController getWebview() {
  WebViewController controller = WebViewController();
  controller.setJavaScriptMode(JavaScriptMode.unrestricted);
  controller.setNavigationDelegate(
    NavigationDelegate(
      onProgress: (int progress) {
        // Update loading bar.
      },
      onPageStarted: (String url) {},
      onPageFinished: (String url) {
        // JS is vibecoded cuz I ain't got time for that bs
        controller.runJavaScript('''
          (function () {
            const yeetBadStuff = () => {
              // Hide Reels navigation item
              document.querySelectorAll('a[href*="/reels"]').forEach(el => {
                const outerDiv = el.closest('span.html-span')?.parentElement;
                if (outerDiv && outerDiv.tagName === 'DIV') {
                  outerDiv.style.display = 'none';
                }
              });

              // Hide "Use the app" banner
              document.querySelectorAll('button').forEach(btn => {
                if (btn.textContent.trim() === 'Use the app') {
                  const outerDiv = btn.closest('[data-visualcompletion="ignore"]')?.parentElement;
                  if (outerDiv && outerDiv.tagName === 'DIV') {
                    outerDiv.style.display = 'none';
                  }
                }
              });
            };

            yeetBadStuff();
            new MutationObserver(yeetBadStuff).observe(document.body, {
              childList: true,
              subtree: true
            });

          })();
        ''');
      },
      onHttpError: (HttpResponseError error) {},
      onWebResourceError: (WebResourceError error) {},
      onUrlChange: (change) async {
        preventReelsNavigation(String url) async {
          if (url.contains('https://www.instagram.com/reels/')) {
            if (await controller.canGoBack()) {
              await controller.goBack();
            } else {
              controller.loadRequest(Uri.parse('https://instagram.com'));
            }
          }
        }

        final url = change.url ?? '';
        await preventReelsNavigation(url);
      },
      onNavigationRequest: (NavigationRequest request) {
        if (request.url.startsWith('https://www.instagram.com/reels/')) {
          return NavigationDecision.prevent;
        }
        return NavigationDecision.navigate;
      },
    ),
  );
  controller.loadRequest(Uri.parse('https://instagram.com'));

  return controller;
}

class _HomePageState extends State<HomePage> {
  @override
  Widget build(BuildContext context) {
    WebViewController controller = getWebview();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (await controller.canGoBack()) {
          await controller.goBack();
        } else {
          if (context.mounted) {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              SystemNavigator.pop();
            }
          }
        }
      },
      child: Scaffold(
        appBar: AppBar(toolbarHeight: 10, backgroundColor: Colors.black),
        body: SizedBox(
          width: MediaQuery.sizeOf(context).width,
          height: MediaQuery.sizeOf(context).height,
          child: SafeArea(child: WebViewWidget(controller: controller)),
        ),
      ),
    );
  }
}
