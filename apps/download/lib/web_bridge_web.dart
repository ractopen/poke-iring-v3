import 'package:web/web.dart' as web;

String readBrowserUserAgent() {
  try {
    return web.window.navigator.userAgent;
  } catch (_) {
    return '';
  }
}

void triggerBrowserDownload(String url, {String? fileName}) {
  try {
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
    anchor.href = url;
    if (fileName != null && fileName.isNotEmpty) {
      anchor.download = fileName;
    }
    anchor.target = '_blank';
    anchor.rel = 'noopener noreferrer';
    anchor.style.display = 'none';
    web.document.body?.appendChild(anchor);
    anchor.click();
    anchor.remove();
  } catch (_) {
    web.window.open(url, '_blank');
  }
}
