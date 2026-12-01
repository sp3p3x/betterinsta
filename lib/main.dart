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

String baseURL = 'https://www.instagram.com/?variant=following';

bool wasViewingStory = false;
DateTime lastStoryExitReload = DateTime.fromMillisecondsSinceEpoch(0);

WebViewController getWebview() {
  WebViewController controller = WebViewController();
  controller.setJavaScriptMode(JavaScriptMode.unrestricted);
  controller.addJavaScriptChannel(
    'ReloadButton',
    onMessageReceived: (JavaScriptMessage message) {
      if (message.message == 'reload') {
        controller.reload();
      }
    },
  );
  controller
    ..setVerticalScrollBarEnabled(false)
    ..setHorizontalScrollBarEnabled(false);
  controller.setNavigationDelegate(
    NavigationDelegate(
      onProgress: (int progress) {
        // Update loading bar.
      },
      onPageStarted: (String url) {},
      onPageFinished: (String url) {},
      onUrlChange: (change) async {
        // Since instagram is SPA (single page application) have to do it here instead of anywhere else

        final url = change.url ?? '';

        final uri = Uri.tryParse(url);
        final path = uri?.path ?? '';

        final isStoryUrl = path.startsWith('/stories/');
        final isHomeUrl = path == '/' || path.isEmpty;

        // check if the changing url is pointing to reels
        if (url.contains('https://www.instagram.com/reels/')) {
          if (await controller.canGoBack()) {
            controller.goBack();
          } else {
            controller.loadRequest(Uri.parse(baseURL));
          }
        }

        // essentially redirect to the "new" homepage which is the following variant if routed to /
        if (url == 'https://www.instagram.com/') {
          controller.loadRequest(Uri.parse(baseURL));
        }

        if (isStoryUrl) {
          wasViewingStory = true;
        } else if (wasViewingStory && isHomeUrl) {
          wasViewingStory = false;
          final now = DateTime.now();
          if (now.difference(lastStoryExitReload).inSeconds >= 3) {
            lastStoryExitReload = now;
            await controller.reload();
            return;
          }
        }

        // JS stuff is mostly vibecoded cuz I ain't got time for that bs

        await controller.runJavaScript('''

(function () {
    const addReloadButton = () => {
        const existing = document.getElementById('__story_reload_btn');
        if (existing) return;

        const profileLink =
            document.querySelector('a[href="/sp3p3x/"]') ||
            document.querySelector('a[href^="/"][role="link"] img[alt*="profile picture" i]')?.closest('a');
        const msgLink = document.querySelector('a[href="/direct/inbox/"]');

        if (!profileLink || !msgLink) return;

        // Find the shared row container holding both Messages and Profile
        let row = profileLink.parentElement;
        while (row && row !== document.body && !row.contains(msgLink)) {
            row = row.parentElement;
        }
        if (!row) return;

        // Get the direct child of `row` that wraps the profile link
        let profileItem = profileLink;
        while (profileItem.parentElement && profileItem.parentElement !== row) {
            profileItem = profileItem.parentElement;
        }
        if (profileItem.parentElement !== row) return;

        const btn = document.createElement('button');
        btn.id = '__story_reload_btn';
        btn.type = 'button';
        btn.textContent = '↻';
        btn.setAttribute('aria-label', 'Reload');

        Object.assign(btn.style, {
            width: '40px',
            height: '40px',
            minWidth: '40px',
            maxWidth: '40px',
            // marginLeft: '4px',
            padding: '0',
            borderRadius: '999px',
            border: '0px solid rgba(255,255,255,0.25)',
            background: 'rgba(0,0,0,0)',
            color: '#fff',
            fontSize: '40px',
            // lineHeight: '26px',
            textAlign: 'center',
            alignSelf: 'center',
            flex: '0 0 26px',
            cursor: 'pointer',
        });

        btn.addEventListener('click', (e) => {
            e.preventDefault();
            e.stopPropagation();
            if (window.ReloadButton) {
                window.ReloadButton.postMessage('reload');
            }
        });

        profileItem.insertAdjacentElement('afterend', btn);
    };
    const hideUnnecessaryStuff = () => {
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

const hideNonStoryHomeBranches = () => {
    const path = window.location.pathname;
    const isHome = path === '/' || path === '';
    if (!isHome) return;

    const href = window.location.href || '';
    const params = new URLSearchParams(window.location.search);
    const isFollowingVariant =
        params.get('variant') === 'following' ||
        href.indexOf('variant=following') !== -1;

    const tray = document.querySelector('[data-pagelet="story_tray"]');
    if (!tray) return;

    let container = tray.parentElement;
    while (container && container !== document.body) {
        const divChildren = Array.from(container.children).filter(
            (el) => el.tagName === 'DIV'
        );

        if (divChildren.length > 1) {
            if (isFollowingVariant) {
                for (const sib of divChildren) {
                    if (sib.dataset.hiddenByStoryFilter === '1') {
                        sib.style.removeProperty('display');
                        delete sib.dataset.hiddenByStoryFilter;
                    }
                }
                return;
            }

            for (const sib of divChildren) {
                if (!sib.contains(tray)) {
                    sib.style.setProperty('display', 'none', 'important');
                    sib.dataset.hiddenByStoryFilter = '1';
                } else {
                    sib.style.removeProperty('display');
                    delete sib.dataset.hiddenByStoryFilter;
                }
            }
            break;
        }
        container = container.parentElement;
    }
};
    const hideExploreFypGrid = () => {
        const path = window.location.pathname;
        if (!path.startsWith('/explore')) return;

        const main = document.querySelector('main[role="main"]') || document.querySelector('main');
        if (!main) return;

        const nav = main.querySelector('nav');
        if (!nav) return;

        const searchInput = nav.querySelector('input[type="search"], input');
        const isSearching =
            (searchInput && searchInput.value.trim().length > 0) ||
            document.activeElement === searchInput;

        for (const child of Array.from(main.children)) {
            if (child.tagName === 'NAV' || child.contains(nav)) {
                child.style.removeProperty('display');
                continue;
            }
            if (child.tagName === 'DIV') {
                if (isSearching) {
                    child.style.removeProperty('display');
                } else {
                    child.style.setProperty('display', 'none', 'important');
                }
            }
        }
    };
const replaceAppBarText = () => {
    try {
        var headerLink = null;
        var priorityLinks = document.querySelectorAll('h1 a, header a');
        for (var i = 0; i < priorityLinks.length; i++) {
            var cand = priorityLinks[i];
            var cHref = cand.getAttribute('href') || '';
            var cText = (cand.textContent || '').trim();
            if (cHref.indexOf('variant=home') !== -1 || cText === 'Following' || cText === 'View Stories') {
                headerLink = cand;
                break;
            }
        }

        if (!headerLink) {
            var allLinks = document.querySelectorAll('a');
            for (var k = 0; k < allLinks.length; k++) {
                var a = allLinks[k];
                var href = a.getAttribute('href') || '';
                var txt = (a.textContent || '').trim();
                if (href.indexOf('variant=home') !== -1 && (txt === 'Following' || txt === 'View Stories')) {
                    headerLink = a;
                    break;
                }
            }
        }

        if (!headerLink) return;

        headerLink.style.setProperty('display', 'inline-flex', 'important');
        headerLink.style.setProperty('align-items', 'center', 'important');
        headerLink.style.setProperty('justify-content', 'center', 'important');
        headerLink.style.setProperty('gap', '12px', 'important');
        headerLink.style.setProperty('width', '100%', 'important');

        var updatedLabel = false;
        var spans = headerLink.querySelectorAll('span');
        for (var j = 0; j < spans.length; j++) {
            var sp = spans[j];
            if (sp.querySelector('svg')) continue;
            for (var n = 0; n < sp.childNodes.length; n++) {
                var node = sp.childNodes[n];
                if (node.nodeType === 3) {
                    var trimmed = (node.nodeValue || '').trim();
                    if (trimmed === 'Following' && node.nodeValue !== 'View Stories') {
                        node.nodeValue = 'View Stories';
                        updatedLabel = true;
                    }
                }
            }
        }

        if (!updatedLabel) {
            for (var m = 0; m < headerLink.childNodes.length; m++) {
                var direct = headerLink.childNodes[m];
                if (direct.nodeType === 3 && (direct.nodeValue || '').trim() === 'Following') {
                    direct.nodeValue = 'View Stories';
                    updatedLabel = true;
                    break;
                }
            }
        }

        if (!updatedLabel) {
            for (var p = 0; p < spans.length; p++) {
                var sEl = spans[p];
                if (sEl.querySelector('svg')) continue;
                if ((sEl.textContent || '').trim() === 'Following' && sEl.children.length === 0) {
                    sEl.textContent = 'View Stories';
                    break;
                }
            }
        }

        var existingCustomSvg = headerLink.querySelector('svg[data-story-icon-applied="1"]');
        var currentSvg = headerLink.querySelector('svg');

        if (!existingCustomSvg && currentSvg) {
            var svgNs = 'http://www.w3.org/2000/svg';
            var newSvg = document.createElementNS(svgNs, 'svg');
            newSvg.setAttribute('aria-label', 'View Stories');
            newSvg.setAttribute('role', 'img');
            newSvg.setAttribute('viewBox', '0 0 24 24');
            newSvg.setAttribute('width', '26');
            newSvg.setAttribute('height', '26');
            newSvg.setAttribute('fill', 'none');
            newSvg.setAttribute('stroke', 'currentColor');
            newSvg.setAttribute('stroke-width', '2.2');
            newSvg.setAttribute('data-story-icon-applied', '1');
            newSvg.style.setProperty('display', 'block', 'important');
            newSvg.style.setProperty('flex-shrink', '0', 'important');

            var circle = document.createElementNS(svgNs, 'circle');
            circle.setAttribute('cx', '12');
            circle.setAttribute('cy', '12');
            circle.setAttribute('r', '9');

            var play = document.createElementNS(svgNs, 'polygon');
            play.setAttribute('points', '10,8.5 16,12 10,15.5');
            play.setAttribute('fill', 'currentColor');
            play.setAttribute('stroke', 'none');

            newSvg.appendChild(circle);
            newSvg.appendChild(play);

            var iconHost = currentSvg.parentElement;
            if (iconHost) {
                if (iconHost.tagName === 'SPAN') {
                    iconHost.style.setProperty('transform', 'none', 'important');
                    iconHost.style.setProperty('display', 'inline-flex', 'important');
                    iconHost.style.setProperty('align-items', 'center', 'important');
                    iconHost.style.setProperty('justify-content', 'center', 'important');
                    iconHost.style.setProperty('margin-right', '4px', 'important');
                }
                iconHost.replaceChild(newSvg, currentSvg);
            }
        }

        var textSpans = headerLink.querySelectorAll('span');
        for (var t = 0; t < textSpans.length; t++) {
            var ts = textSpans[t];
            if (!ts.querySelector('svg[data-story-icon-applied="1"]') && !ts.querySelector('svg')) {
                ts.style.setProperty('display', 'inline-flex', 'important');
                ts.style.setProperty('align-items', 'center', 'important');
                ts.style.setProperty('font-size', '15px', 'important');
                ts.style.setProperty('font-weight', '600', 'important');
                ts.style.setProperty('line-height', '1', 'important');
            }
        }
    } catch (e) {}
};
const addBackButtonBeforeIgLogo = () => {
  try {
    var igLogoSvg = document.querySelector('nav svg[aria-label="Instagram"], header svg[aria-label="Instagram"], svg[aria-label="Instagram"]');
    if (!igLogoSvg) return;

    var logoTrigger = igLogoSvg.closest('[role="button"]') || igLogoSvg.closest('a') || igLogoSvg.parentElement;
    if (!logoTrigger || !logoTrigger.parentElement) return;

    logoTrigger.style.setProperty('display', 'none', 'important');
    logoTrigger.setAttribute('aria-hidden', 'true');

    var existing = document.getElementById('__custom_ig_back_btn');
    if (existing) {
      if (existing.isConnected) return;
      existing.remove();
    }

    var hostRow = logoTrigger.parentElement;
    hostRow.style.setProperty('display', 'inline-flex', 'important');
    hostRow.style.setProperty('align-items', 'center', 'important');
    hostRow.style.setProperty('flex-direction', 'row', 'important');
    hostRow.style.setProperty('flex-wrap', 'nowrap', 'important');
    hostRow.style.setProperty('gap', '6px', 'important');

    var backBtn = document.createElement('button');
    backBtn.id = '__custom_ig_back_btn';
    backBtn.type = 'button';
    backBtn.setAttribute('aria-label', 'View Posts');
    backBtn.style.setProperty('display', 'inline-flex', 'important');
    backBtn.style.setProperty('align-items', 'center', 'important');
    backBtn.style.setProperty('justify-content', 'center', 'important');
    backBtn.style.setProperty('gap', '6px', 'important');
    backBtn.style.setProperty('width', 'auto', 'important');
    backBtn.style.setProperty('height', '40px', 'important');
    backBtn.style.setProperty('padding', '0 6px', 'important');
    backBtn.style.setProperty('margin', '0', 'important');
    backBtn.style.setProperty('border', '0', 'important');
    backBtn.style.setProperty('background', 'transparent', 'important');
    backBtn.style.setProperty('color', 'currentColor', 'important');
    backBtn.style.setProperty('cursor', 'pointer', 'important');
    backBtn.style.setProperty('flex-shrink', '0', 'important');
    backBtn.style.setProperty('white-space', 'nowrap', 'important');

    var svgNs = 'http://www.w3.org/2000/svg';
    var arrowSvg = document.createElementNS(svgNs, 'svg');
    arrowSvg.setAttribute('aria-hidden', 'true');
    arrowSvg.setAttribute('viewBox', '0 0 24 24');
    arrowSvg.setAttribute('width', '32');
    arrowSvg.setAttribute('height', '32');
    arrowSvg.setAttribute('fill', 'none');
    arrowSvg.setAttribute('stroke', 'currentColor');
    arrowSvg.setAttribute('stroke-width', '2.8');
    arrowSvg.setAttribute('stroke-linecap', 'round');
    arrowSvg.setAttribute('stroke-linejoin', 'round');
    arrowSvg.style.setProperty('flex-shrink', '0', 'important');

    var polyline = document.createElementNS(svgNs, 'polyline');
    polyline.setAttribute('points', '15 18 9 12 15 6');

    arrowSvg.appendChild(polyline);

    var labelSpan = document.createElement('span');
    labelSpan.textContent = 'View Posts';
    labelSpan.style.setProperty('font-size', '15px', 'important');
    labelSpan.style.setProperty('font-weight', '600', 'important');
    labelSpan.style.setProperty('line-height', '1', 'important');
    labelSpan.style.setProperty('color', 'currentColor', 'important');

    backBtn.appendChild(arrowSvg);
    backBtn.appendChild(labelSpan);

    backBtn.addEventListener('click', function(ev) {
      ev.preventDefault();
      ev.stopPropagation();
      if (typeof window.markFollowingTransition === 'function') {
        window.markFollowingTransition();
      }
      window.location.assign('/?variant=following');
    }, true);

    hostRow.insertBefore(backBtn, logoTrigger);
  } catch (e) {}
};


const applyStoryTrayGrid = () => {
        try {
            var tray = document.querySelector('[data-pagelet="story_tray"]');
            var btn0 = tray ? tray.querySelector('[role="button"]') : null;
            var row = btn0 ? btn0.parentElement : null;
            var scroller = row ? row.parentElement : null;
            if (!row || !scroller) return 'missing';
            scroller.scrollLeft = 600;
            scroller.dispatchEvent(new Event('scroll', { bubbles: true }));
        setTimeout(() => {
                if (scroller) {
                    scroller.style.setProperty('width', '100%', 'important');
                    scroller.style.setProperty('max-width', '100%', 'important');
                    scroller.style.setProperty('overflow-x', 'clip', 'important');
                    scroller.style.setProperty('overflow-y', 'visible', 'important');
    
            }
            row.style.setProperty('display', 'grid', 'important');
            row.style.setProperty('grid-template-columns', 'repeat(3, minmax(0, 1fr))', 'important');
            row.style.setProperty('gap', '12px 6px', 'important');
            row.style.setProperty('padding-left', '6px', 'important');
            row.style.setProperty('padding-right', '6px', 'important');
            row.style.setProperty('width', '100%', 'important');
            row.style.setProperty('max-width', '100%', 'important');
            row.style.setProperty('box-sizing', 'border-box', 'important');
            row.style.setProperty('position', 'static', 'important');
            var items = row.children;
            for (var j = 0; j < items.length; j++) {
                    items[j].style.setProperty('min-width', '0', 'important');
                    items[j].style.setProperty('margin', '0', 'important');
    
            }
        }, 200);
    } catch (e) { }
};

const hideScrollbars = () => {
  try {
    if (document.getElementById('__sp_hide_scrollbars')) return;
    const style = document.createElement('style');
    style.id = '__sp_hide_scrollbars';
    style.textContent = `
      *::-webkit-scrollbar,
      *::-webkit-scrollbar-track,
      *::-webkit-scrollbar-thumb {
        display: none !important;
        width: 0 !important;
        height: 0 !important;
        background: transparent !important;
      }
      * {
        scrollbar-width: none !important;
        -ms-overflow-style: none !important;
      }
    `;
    (document.head || document.documentElement).appendChild(style);
  } catch (e) {}
};
const setupDoubleTapLike = () => {
  if (window.__sp_dtap_init) return;
  window.__sp_dtap_init = true;

  if (!document.getElementById('__sp_dtap_heart_style')) {
    const style = document.createElement('style');
    style.id = '__sp_dtap_heart_style';
    style.textContent = `
      @keyframes __sp_heart_pop {
        0% {
          opacity: 0;
          transform: translate(-50%, -50%) scale(0.35) rotate(-12deg);
        }
        25% {
          opacity: 0.96;
          transform: translate(-50%, -50%) scale(1.18) rotate(4deg);
        }
        45% {
          opacity: 1;
          transform: translate(-50%, -50%) scale(0.98) rotate(0deg);
        }
        80% {
          opacity: 0.9;
          transform: translate(-50%, -50%) scale(1.04) translateY(-6px);
        }
        100% {
          opacity: 0;
          transform: translate(-50%, -50%) scale(1.2) translateY(-18px);
        }
      }
      .__sp_dtap_heart {
        position: fixed;
        z-index: 999999;
        pointer-events: none;
        width: 84px;
        height: 84px;
        filter: drop-shadow(0 6px 18px rgba(0, 0, 0, 0.35));
        animation: __sp_heart_pop 650ms cubic-bezier(0.22, 1, 0.36, 1) forwards;
      }
    `;
    (document.head || document.documentElement).appendChild(style);
  }

  const showHeartAnimation = (x, y) => {
    try {
      const heart = document.createElement('div');
      heart.className = '__sp_dtap_heart';
      heart.style.left = `\${x}px`;
      heart.style.top = `\${y}px`;
      heart.innerHTML = `
        <svg viewBox="0 0 24 24" width="84" height="84" fill="#ff3040" aria-hidden="true">
          <path d="M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3c1.74 0 3.41.81 4.5 2.09C13.09 3.81 14.76 3 16.5 3 19.58 3 22 5.42 22 8.5c0 3.78-3.4 6.86-8.55 11.54L12 21.35z"/>
        </svg>
      `;
      (document.body || document.documentElement).appendChild(heart);
      heart.addEventListener('animationend', () => heart.remove(), { once: true });
      setTimeout(() => heart.remove(), 750);
    } catch (e) {}
  };

  let lastTapTime = 0;
  let lastTapX = 0;
  let lastTapY = 0;

  const triggerLikeControl = (likeSvg) => {
    if (!likeSvg) return false;

    let target = likeSvg.closest('button, [role="button"], [tabindex]');
    if (!target) {
      let el = likeSvg.parentElement;
      for (let i = 0; i < 4 && el; i++) {
        const style = window.getComputedStyle(el);
        if (style.cursor === 'pointer' || el.getAttribute('role') === 'button') {
          target = el;
          break;
        }
        el = el.parentElement;
      }
      target = target || likeSvg.parentElement;
    }

    if (!target) return false;

    const opts = { bubbles: true, cancelable: true, view: window };
    target.dispatchEvent(new PointerEvent('pointerdown', opts));
    target.dispatchEvent(new MouseEvent('mousedown', opts));
    target.dispatchEvent(new PointerEvent('pointerup', opts));
    target.dispatchEvent(new MouseEvent('mouseup', opts));
    target.dispatchEvent(new MouseEvent('click', opts));
    if (typeof target.click === 'function') {
      target.click();
    }
    return true;
  };

  document.addEventListener('touchend', (e) => {
    if (e.changedTouches.length !== 1) return;
    const touch = e.changedTouches[0];
    const now = Date.now();
    const dt = now - lastTapTime;
    const dist = Math.hypot(touch.clientX - lastTapX, touch.clientY - lastTapY);

    lastTapTime = now;
    lastTapX = touch.clientX;
    lastTapY = touch.clientY;

    if (dt > 40 && dt < 320 && dist < 40) {
      const article = e.target.closest('article');
      if (!article || !article.querySelector('video')) return;
      if (e.target.closest('a, button, input, textarea, [role="button"]')) return;

      const likeSvg = article.querySelector('svg[aria-label="Like"]');
      triggerLikeControl(likeSvg);
      // Show the heart pop even if the post was already liked
      showHeartAnimation(touch.clientX, touch.clientY);
    }
  }, true);
};
    const runCleanup = () => {
    setupDoubleTapLike();
        addReloadButton();
        hideUnnecessaryStuff();
        hideExploreFypGrid();
        hideNonStoryHomeBranches();
        applyStoryTrayGrid();
        replaceAppBarText();
        addBackButtonBeforeIgLogo();
        hideScrollbars();
    };

    // Wrap SPA history changes once
    if (!window.__spaHooksInstalled) {
        window.__spaHooksInstalled = true;
        for (const fn of ['pushState', 'replaceState']) {
            const orig = history[fn];
            history[fn] = function (...args) {
                const ret = orig.apply(this, args);
                requestAnimationFrame(runCleanup);
                return ret;
            };
        }
        window.addEventListener('popstate', () => requestAnimationFrame(runCleanup));
    }

    if (!window.__yeetObserver && document.body) {
        window.__yeetObserver = new MutationObserver(() => {
            requestAnimationFrame(runCleanup);
        });
        window.__yeetObserver.observe(document.body, {
            childList: true,
            subtree: true,
        });
    }
})();
        ''');
      },
      onHttpError: (HttpResponseError error) {},
      onWebResourceError: (WebResourceError error) {},
      onNavigationRequest: (NavigationRequest request) {
        if (request.url.startsWith('https://www.instagram.com/reels/')) {
          return NavigationDecision.prevent;
        }
        return NavigationDecision.navigate;
      },
    ),
  );
  controller.loadRequest(Uri.parse(baseURL));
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

        final uri = Uri.tryParse(await controller.currentUrl() ?? '');
        final isHome = uri == null || uri.path.isEmpty || uri.path == '/';
        final isFollowing = uri?.queryParameters['variant'] == 'following';

        if (isHome && !isFollowing) {
          await controller.loadRequest(
            Uri.parse('https://www.instagram.com/?variant=following'),
          );
          return;
        }

        if (await controller.canGoBack()) {
          await controller.goBack();
        } else if (context.mounted) {
          if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          } else {
            SystemNavigator.pop();
          }
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(toolbarHeight: 10, backgroundColor: Colors.black),
        body: SizedBox.expand(
          child: SafeArea(child: WebViewWidget(controller: controller)),
        ),
      ),
    );
  }
}
