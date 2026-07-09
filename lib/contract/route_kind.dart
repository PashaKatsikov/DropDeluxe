/// Which experience this install has locked onto.
///
///  * [webPath]  — the shell previously routed the user to the WebView.
///  * [gamePath] — the shell previously routed the user to the game.
///  * [blank]    — first launch, still undecided.
enum RouteKind {
  webPath,
  gamePath,
  blank;

  static RouteKind fromWire(String? raw) {
    switch (raw) {
      case 'web':
        return RouteKind.webPath;
      case 'game':
        return RouteKind.gamePath;
      default:
        return RouteKind.blank;
    }
  }

  String toWire() {
    switch (this) {
      case RouteKind.webPath:
        return 'web';
      case RouteKind.gamePath:
        return 'game';
      case RouteKind.blank:
        return '';
    }
  }
}
