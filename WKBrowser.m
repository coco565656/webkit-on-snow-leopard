#import <Cocoa/Cocoa.h>
#import <objc/runtime.h>
#ifndef NS_CLASS_DEPRECATED_MAC
#define NS_CLASS_DEPRECATED_MAC(...)
#define NS_ENUM_DEPRECATED_MAC(...)
#endif
#import <WebKitLegacy/WebKitAvailability.h>
#import <WebKitLegacy/WebKit.h>
#import "BrowserLibrary.h"
#import "WKBrowserChrome.h"

extern BOOL WKRegisterHTTPS(void);

@interface WebPreferences (WKBrowserExperimentalPreferences)
- (void)setResizeObserverEnabled:(BOOL)enabled;
- (void)setIntersectionObserverEnabled:(BOOL)enabled;
- (void)setUserTimingEnabled:(BOOL)enabled;
- (void)setDialogElementEnabled:(BOOL)enabled;
@end

@interface WKTab : NSTabViewItem {
    NSString *_address;
    NSString *_status;
}
@property (copy) NSString *address;
@property (copy) NSString *status;
@end

@implementation WKTab
@synthesize address = _address;
@synthesize status = _status;
- (void)dealloc
{
    [_address release];
    [_status release];
    [super dealloc];
}
@end

@interface WKBrowser : NSObject <NSApplicationDelegate, WebFrameLoadDelegate, WebPolicyDelegate, WebDownloadDelegate, NSMenuDelegate, NSTabViewDelegate> {
    NSWindow *_window;
    NSView *_favorites;
    NSTextField *_address;
    NSTextField *_status;
    NSTabView *_tabs;
    WKBrowserTabStrip *_tabStrip;
    BOOL _bookmarkMarked;
    BOOL _reloadShowsStop;
    NSButton *_back;
    NSButton *_forward;
    NSButton *_reload;
    NSButton *_bookmark;
    WKBrowserLibrary *_library;
    NSMutableArray *_closedTabs;
    NSMenu *_bookmarksMenu;
    NSMenu *_historyMenu;
    NSMenu *_tabsMenu;
    NSString *_lastSearch;
    NSUInteger _diagnosticMessages;
    NSURL *_pendingFile;
    BOOL _diagnostics;
}
- (void)refreshFavorites;
- (void)openLocation:(id)sender;
@end

// WebKit 610 queries this selector while translating mouse events. Snow Leopard's
// AppKit uses right-click and Control-click for the same context-menu gesture.
static NSInteger WKMenuTypeForEvent(id menuClass, SEL selector, NSEvent *event)
{
    enum { NoMenu, ContextMenu };
    if ([event type] == NSRightMouseDown || [event type] == NSRightMouseUp)
        return ContextMenu;
    if (([event type] == NSLeftMouseDown || [event type] == NSLeftMouseUp)
        && ([event modifierFlags] & NSControlKeyMask))
        return ContextMenu;
    return NoMenu;
}

static BOOL WKButtonCellStateAnimationRunning(id cell, SEL selector)
{
    return NO;
}

static void WKSetButtonHighlighted(NSButtonCell *cell, SEL selector, BOOL highlighted, BOOL animated)
{
    [cell setHighlighted:highlighted];
}

static BOOL isWatDemo(NSURL *page)
{
    return [[page scheme] isEqualToString:@"https"] && [[page host] isEqualToString:@"webassembly.github.io"]
        && (![page port] || [[page port] integerValue] == 443)
        && ([[page path] isEqualToString:@"/wabt/demo/wat2wasm"] || [[page path] isEqualToString:@"/wabt/demo/wat2wasm/"]);
}

static NSMenu *addMenu(NSMenu *menu, NSString *title)
{
    NSMenuItem *item = [[[NSMenuItem alloc] initWithTitle:title action:NULL keyEquivalent:@""] autorelease];
    NSMenu *submenu = [[[NSMenu alloc] initWithTitle:title] autorelease];
    [menu addItem:item];
    [item setSubmenu:submenu];
    return submenu;
}

static void addCommand(NSMenu *menu, NSString *title, id target, SEL action, NSString *key)
{
    [[menu addItemWithTitle:title action:action keyEquivalent:key] setTarget:target];
}

static BOOL isWebURL(NSURL *url)
{
    NSString *scheme = [[url scheme] lowercaseString];
    return [url host] && ([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]);
}

@implementation WKBrowser

- (WKTab *)selectedTab { return (WKTab *)[_tabs selectedTabViewItem]; }
- (WebView *)selectedView { return (WebView *)[[self selectedTab] view]; }

- (WKTab *)tabForView:(WebView *)view
{
    for (WKTab *tab in [_tabs tabViewItems]) {
        if ([tab view] == view)
            return tab;
    }
    return nil;
}

- (void)updateControls
{
    WKTab *tab = [self selectedTab];
    WebView *view = (WebView *)[tab view];
    NSString *title = [tab label];
    [_window setTitle:[title length] ? title : @"WKBrowser"];
    [_address setStringValue:[tab address] ?: @""];
    [_status setStringValue:[tab status] ?: @""];
    [_back setEnabled:[view canGoBack]];
    [_forward setEnabled:[view canGoForward]];
    BOOL loading = [view isLoading];
    if (_reloadShowsStop != loading) {
        _reloadShowsStop = loading;
        [_reload setImage:WKIcon(loading ? WKStop : WKReload, NO)];
        [_reload setToolTip:loading ? @"Stop Loading" : @"Reload"];
        [_reload setAction:loading ? @selector(stop:) : @selector(reload:)];
    }
    NSURL *url = [NSURL URLWithString:[view mainFrameURL] ?: @""];
    [_bookmark setEnabled:isWebURL(url)];
    BOOL bookmarked = [_library isBookmarked:url];
    if (_bookmarkMarked != bookmarked) {
        _bookmarkMarked = bookmarked;
        [_bookmark setImage:WKIcon(WKBookmark, bookmarked)];
        [_bookmark setToolTip:bookmarked ? @"Bookmark Saved" : @"Bookmark This Page"];
    }
    [_tabStrip synchronize];
}

- (void)loadURL:(NSURL *)url inTab:(WKTab *)tab
{
    if (!isWebURL(url) && ![url isFileURL]) {
        [tab setStatus:@"Enter a valid HTTP, HTTPS, or file URL."];
        if (tab == [self selectedTab])
            [_status setStringValue:[tab status]];
        return;
    }
    [tab setAddress:[url absoluteString]];
    WebView *view = (WebView *)[tab view];
    [[view mainFrame] loadRequest:[NSURLRequest requestWithURL:url]];
    if (tab == [self selectedTab]) {
        [self updateControls];
        [_window makeFirstResponder:view];
    }
}

- (void)loadURL:(NSURL *)url
{
    [_window makeKeyAndOrderFront:nil];
    [self loadURL:url inTab:[self selectedTab]];
}

- (WKTab *)addTabWithURL:(NSURL *)url select:(BOOL)select
{
    WKTab *tab = [[[WKTab alloc] initWithIdentifier:nil] autorelease];
    [tab setLabel:@"New Tab"];
    WebView *view = [[[WebView alloc] initWithFrame:[_tabs contentRect] frameName:nil
        groupName:@"WKBrowser"] autorelease];
    [view setFrameLoadDelegate:self];
    [view setPolicyDelegate:self];
    [view setDownloadDelegate:self];
    if (_diagnostics)
        [view setUIDelegate:(id<WebUIDelegate>)self];
    [view setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable];
    WebPreferences *preferences = [view preferences];
    [preferences setPlugInsEnabled:NO];
    [preferences setJavaEnabled:NO];
    if ([preferences respondsToSelector:@selector(setResizeObserverEnabled:)])
        [preferences setResizeObserverEnabled:YES];
    if ([preferences respondsToSelector:@selector(setIntersectionObserverEnabled:)])
        [preferences setIntersectionObserverEnabled:YES];
    if ([preferences respondsToSelector:@selector(setUserTimingEnabled:)])
        [preferences setUserTimingEnabled:YES];
    if ([preferences respondsToSelector:@selector(setDialogElementEnabled:)])
        [preferences setDialogElementEnabled:YES];
    [tab setView:view];
    [_tabs addTabViewItem:tab];
    if (select) {
        [_window makeFirstResponder:nil];
        [_tabs selectTabViewItem:tab];
    } else
        [_tabStrip synchronize];
    if (url)
        [self loadURL:url inTab:tab];
    return tab;
}

- (void)newTab:(id)sender
{
    [self addTabWithURL:nil select:YES];
    [self openLocation:nil];
}

- (void)closeTab:(id)sender
{
    WKTab *tab = [self selectedTab];
    WebView *view = (WebView *)[tab view];
    NSURL *url = [NSURL URLWithString:[tab address] ?: @""];
    if (isWebURL(url) || [url isFileURL]) {
        [_closedTabs addObject:url];
        if ([_closedTabs count] > 25)
            [_closedTabs removeObjectAtIndex:0];
    }
    [view setFrameLoadDelegate:nil];
    [view setPolicyDelegate:nil];
    [view setUIDelegate:nil];
    [view setDownloadDelegate:nil];
    [[view mainFrame] stopLoading];
    if ([_tabs numberOfTabViewItems] == 1)
        [self addTabWithURL:nil select:YES];
    [_tabs removeTabViewItem:tab];
    [self updateControls];
}

- (void)reopenTab:(id)sender
{
    NSURL *url = [[[_closedTabs lastObject] retain] autorelease];
    if (url) {
        [_closedTabs removeLastObject];
        [self addTabWithURL:url select:YES];
    }
}

- (void)selectNextTab:(id)sender
{
    [_window makeFirstResponder:nil];
    [_tabs selectNextTabViewItem:nil];
}

- (void)selectPreviousTab:(id)sender
{
    [_window makeFirstResponder:nil];
    [_tabs selectPreviousTabViewItem:nil];
}

- (void)tabView:(NSTabView *)tabView didSelectTabViewItem:(NSTabViewItem *)tabViewItem
{
    [self updateControls];
}

- (void)searchForQuery:(NSString *)text
{
    NSString *query = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (![query length])
        return;
    CFStringRef escaped = CFURLCreateStringByAddingPercentEscapes(NULL, (CFStringRef)query,
        NULL, CFSTR("!$&'()*+,;=/?#[]@:%"), kCFStringEncodingUTF8);
    if (!escaped)
        return;
    NSString *address = [@"https://duckduckgo.com/?q=" stringByAppendingString:(NSString *)escaped];
    CFRelease(escaped);
    [self loadURL:[NSURL URLWithString:address]];
}

- (void)search:(NSSearchField *)sender
{
    [self searchForQuery:[sender stringValue]];
}

- (void)go:(id)sender
{
    NSString *address = [[_address stringValue]
        stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (![address length])
        return;
    if ([address rangeOfString:@"://"].location == NSNotFound) {
        BOOL whitespace = [address rangeOfCharacterFromSet:[NSCharacterSet whitespaceCharacterSet]].location != NSNotFound;
        BOOL host = [address rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@".:"]].location != NSNotFound
            || [address isEqualToString:@"localhost"];
        if (whitespace || !host) {
            [self searchForQuery:address];
            return;
        }
        address = [@"https://" stringByAppendingString:address];
    }
    [self loadURL:[NSURL URLWithString:address]];
}

- (void)back:(id)sender { [[self selectedView] goBack]; }
- (void)forward:(id)sender { [[self selectedView] goForward]; }
- (void)reload:(id)sender { [[[self selectedView] mainFrame] reload]; }
- (void)stop:(id)sender
{
    [[[self selectedView] mainFrame] stopLoading];
    [[self selectedTab] setStatus:@"Stopped"];
    [self updateControls];
}

- (void)openLocation:(id)sender
{
    [_window makeFirstResponder:_address];
    [_address selectText:nil];
}

- (void)openFile:(id)sender
{
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    if ([panel runModal] == NSOKButton)
        [self loadURL:[NSURL fileURLWithPath:[panel filename]]];
}

- (BOOL)application:(NSApplication *)application openFile:(NSString *)filename
{
    NSURL *url = [NSURL fileURLWithPath:filename];
    if (_window)
        [self addTabWithURL:url select:YES];
    else {
        [_pendingFile release];
        _pendingFile = [url retain];
    }
    return YES;
}

- (void)addBookmark:(id)sender
{
    WebView *view = [self selectedView];
    NSURL *url = [NSURL URLWithString:[view mainFrameURL] ?: @""];
    if (!isWebURL(url))
        return;
    [_library addBookmarkForURL:url title:[view mainFrameTitle]];
    [self refreshFavorites];
    [[self selectedTab] setStatus:@"Bookmark saved"];
    [self updateControls];
}

- (void)openFavorite:(NSButton *)button
{
    [self loadURL:[NSURL URLWithString:[[button cell] representedObject]]];
}

- (void)refreshFavorites
{
    NSArray *old = [[[_favorites subviews] copy] autorelease];
    for (unsigned i = 0; i < [old count]; ++i) [[old objectAtIndex:i] removeFromSuperview];
    NSArray *entries = [_library entriesInCollection:WKBookmarks];
    float x = 0;
    for (unsigned i = 0; i < [entries count]; ++i) {
        NSDictionary *entry = [entries objectAtIndex:i];
        NSString *title = [entry objectForKey:@"title"];
        NSButton *link = [[[NSButton alloc] initWithFrame:NSZeroRect] autorelease];
        [link setBordered:NO];
        [link setTitle:title];
        [link setFont:[NSFont boldSystemFontOfSize:11]];
        [link setTarget:self];
        [link setAction:@selector(openFavorite:)];
        NSString *url = [entry objectForKey:@"url"];
        [[link cell] setRepresentedObject:url];
        [link setToolTip:url];
        [link sizeToFit];
        float width = MIN(180, NSWidth([link frame])+8);
        [link setFrame:NSMakeRect(x, 1, width, 20)];
        [_favorites addSubview:link];
        x += width;
        if (x >= 1800) break;
    }
}

- (void)showBookmarks:(id)sender { [_library showCollection:WKBookmarks]; }
- (void)showHistory:(id)sender { [_library showCollection:WKHistory]; }

- (void)findNext:(id)sender
{
    if ([_lastSearch length]) {
        BOOL found = [[self selectedView] searchFor:_lastSearch direction:YES caseSensitive:NO wrap:YES];
        [[self selectedTab] setStatus:found ? @"" : @"Text not found"];
        [_status setStringValue:[[self selectedTab] status]];
    }
}

- (void)findInPage:(id)sender
{
    NSAlert *dialog = [[[NSAlert alloc] init] autorelease];
    [dialog setMessageText:@"Find on Page"];
    [dialog addButtonWithTitle:@"Find"];
    [dialog addButtonWithTitle:@"Cancel"];
    NSTextField *field = [[[NSTextField alloc] initWithFrame:NSMakeRect(0, 0, 295, 22)] autorelease];
    [field setStringValue:_lastSearch ?: @""];
    [dialog setAccessoryView:field];
    [[dialog window] setInitialFirstResponder:field];
    if ([dialog runModal] == NSAlertFirstButtonReturn) {
        [_lastSearch release];
        _lastSearch = [[field stringValue] copy];
        [self findNext:nil];
    }
}

- (void)zoomIn:(id)sender { [[self selectedView] makeTextLarger:nil]; }
- (void)zoomOut:(id)sender { [[self selectedView] makeTextSmaller:nil]; }
- (void)resetZoom:(id)sender { [[self selectedView] makeTextStandardSize:nil]; }

- (void)selectMenuTab:(NSMenuItem *)item
{
    [_window makeFirstResponder:nil];
    [_tabs selectTabViewItem:[item representedObject]];
}

- (void)openMenuEntry:(NSMenuItem *)item
{
    [self loadURL:[NSURL URLWithString:[item representedObject]]];
}

- (void)menuNeedsUpdate:(NSMenu *)menu
{
    if (menu == _tabsMenu) {
        while ([menu numberOfItems] > 2)
            [menu removeItemAtIndex:[menu numberOfItems] - 1];
        [menu addItem:[NSMenuItem separatorItem]];
        for (WKTab *tab in [_tabs tabViewItems]) {
            NSMenuItem *item = [menu addItemWithTitle:[tab label] action:@selector(selectMenuTab:) keyEquivalent:@""];
            [item setTarget:self];
            [item setRepresentedObject:tab];
            [item setState:tab == [self selectedTab] ? NSOnState : NSOffState];
        }
        return;
    }
    if (menu != _historyMenu && menu != _bookmarksMenu)
        return;
    BOOL bookmarks = menu == _bookmarksMenu;
    NSInteger baseCount = bookmarks ? 2 : 1;
    while ([menu numberOfItems] > baseCount)
        [menu removeItemAtIndex:[menu numberOfItems] - 1];
    NSArray *entries = [_library entriesInCollection:bookmarks ? WKBookmarks : WKHistory];
    if ([entries count])
        [menu addItem:[NSMenuItem separatorItem]];
    for (NSUInteger index = 0; index < MIN([entries count], 15); ++index) {
        NSDictionary *entry = [entries objectAtIndex:index];
        NSMenuItem *item = [menu addItemWithTitle:[entry objectForKey:@"title"]
            action:@selector(openMenuEntry:) keyEquivalent:@""];
        [item setTarget:self];
        [item setRepresentedObject:[entry objectForKey:@"url"]];
    }
}

- (void)makeMenu
{
    NSMenu *menu = [[[NSMenu alloc] initWithTitle:@""] autorelease];
    NSMenu *application = addMenu(menu, @"WKBrowser");
    addCommand(application, @"Quit WKBrowser", nil, @selector(terminate:), @"q");

    NSMenu *file = addMenu(menu, @"File");
    addCommand(file, @"New Tab", self, @selector(newTab:), @"t");
    addCommand(file, @"Open Location…", self, @selector(openLocation:), @"l");
    addCommand(file, @"Open File…", self, @selector(openFile:), @"o");
    addCommand(file, @"Close Tab", self, @selector(closeTab:), @"w");
    addCommand(file, @"Reopen Closed Tab", self, @selector(reopenTab:), @"T");

    NSMenu *edit = addMenu(menu, @"Edit");
    addCommand(edit, @"Cut", nil, @selector(cut:), @"x");
    addCommand(edit, @"Copy", nil, @selector(copy:), @"c");
    addCommand(edit, @"Paste", nil, @selector(paste:), @"v");
    addCommand(edit, @"Select All", nil, @selector(selectAll:), @"a");
    [edit addItem:[NSMenuItem separatorItem]];
    addCommand(edit, @"Find on Page…", self, @selector(findInPage:), @"f");
    addCommand(edit, @"Find Next", self, @selector(findNext:), @"g");

    NSMenu *view = addMenu(menu, @"View");
    addCommand(view, @"Reload", self, @selector(reload:), @"r");
    addCommand(view, @"Larger Text", self, @selector(zoomIn:), @"=");
    addCommand(view, @"Smaller Text", self, @selector(zoomOut:), @"-");
    addCommand(view, @"Actual Text Size", self, @selector(resetZoom:), @"0");
    addCommand(view, @"Back", self, @selector(back:), @"[");
    addCommand(view, @"Forward", self, @selector(forward:), @"]");

    _tabsMenu = addMenu(menu, @"Tabs");
    addCommand(_tabsMenu, @"Previous Tab", self, @selector(selectPreviousTab:), @"{");
    addCommand(_tabsMenu, @"Next Tab", self, @selector(selectNextTab:), @"}");
    [_tabsMenu setDelegate:self];

    _historyMenu = addMenu(menu, @"History");
    addCommand(_historyMenu, @"Show History", self, @selector(showHistory:), @"y");
    [_historyMenu setDelegate:self];

    _bookmarksMenu = addMenu(menu, @"Bookmarks");
    addCommand(_bookmarksMenu, @"Bookmark This Page", self, @selector(addBookmark:), @"d");
    addCommand(_bookmarksMenu, @"Show Bookmarks", self, @selector(showBookmarks:), @"");
    [_bookmarksMenu setDelegate:self];
    [NSApp setMainMenu:menu];
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification
{
    BOOL httpsReady = WKRegisterHTTPS();
    _library = [[WKBrowserLibrary alloc] initWithTarget:self openAction:@selector(loadURL:)];
    _closedTabs = [[NSMutableArray alloc] init];
    [self makeMenu];
    _window = [[NSWindow alloc] initWithContentRect:NSMakeRect(100, 100, 1000, 680)
        styleMask:NSTitledWindowMask | NSClosableWindowMask | NSMiniaturizableWindowMask | NSResizableWindowMask
        backing:NSBackingStoreBuffered defer:NO];
    [_window setTitle:@"WKBrowser"];
    [_window setMinSize:NSMakeSize(610, 300)];
    NSView *content = [_window contentView];

    _tabs = [[NSTabView alloc] initWithFrame:NSMakeRect(0, 20, 1000, 588)];
    [_tabs setTabViewType:NSNoTabsNoBorder];
    [_tabs setDelegate:self];
    [_tabs setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable];
    [content addSubview:_tabs];

    WKNavigationBar *toolbar = [[[WKNavigationBar alloc] initWithFrame:NSMakeRect(0, 632, 1000, 48)] autorelease];
    [toolbar setAutoresizingMask:NSViewWidthSizable | NSViewMinYMargin];
    [content addSubview:toolbar];
    _back = WKNavigationButton(NSMakeRect(8, 23, 27, 23), WKBack, @"Back", self, @selector(back:));
    _forward = WKNavigationButton(NSMakeRect(35, 23, 26, 23), WKForward, @"Forward", self, @selector(forward:));
    _bookmark = WKNavigationButton(NSMakeRect(69, 23, 27, 23), WKBookmark, @"Bookmark This Page", self, @selector(addBookmark:));
    [toolbar addSubview:_back];
    [toolbar addSubview:_forward];
    [toolbar addSubview:_bookmark];

    _address = [[NSTextField alloc] initWithFrame:NSMakeRect(97, 26, 555, 18)];
    [_address setAutoresizingMask:NSViewWidthSizable];
    [_address setBordered:NO];
    [_address setDrawsBackground:NO];
    [_address setFont:[NSFont systemFontOfSize:12]];
    NSTextField *addressBezel = [[[NSTextField alloc] initWithFrame:NSMakeRect(91, 23, 588, 23)] autorelease];
    [addressBezel setEditable:NO];
    [addressBezel setSelectable:NO];
    [addressBezel setBezelStyle:NSTextFieldSquareBezel];
    [addressBezel setAutoresizingMask:NSViewWidthSizable];
    [toolbar addSubview:addressBezel positioned:NSWindowBelow relativeTo:_bookmark];
    [_address setTarget:self];
    [_address setAction:@selector(go:)];
    [[_address cell] setUsesSingleLineMode:YES];
    [[_address cell] setPlaceholderString:@"Enter a URL"];
    [toolbar addSubview:_address];

    _reload = WKIconButton(NSMakeRect(653, 24, 23, 20), WKReload, @"Reload", self, @selector(reload:));
    [_reload setAutoresizingMask:NSViewMinXMargin];
    [toolbar addSubview:_reload];

    NSSearchField *search = [[[NSSearchField alloc] initWithFrame:NSMakeRect(686, 23, 306, 23)] autorelease];
    [search setAutoresizingMask:NSViewMinXMargin];
    [[search cell] setPlaceholderString:@"Search the Web"];
    [[search cell] setSendsWholeSearchString:YES];
    [search setTarget:self];
    [search setAction:@selector(search:)];
    [toolbar addSubview:search];

    NSButton *bookmarks = WKIconButton(NSMakeRect(7, 1, 24, 20), WKBookmark, @"Show Bookmarks", self, @selector(showBookmarks:));
    [bookmarks setImage:WKSafariImage(@"BookmarksButton")];
    [toolbar addSubview:bookmarks];
    NSButton *history = WKIconButton(NSMakeRect(37, 1, 24, 20), WKBack, @"Show History", self, @selector(showHistory:));
    [history setImage:WKSafariImage(@"TopSitesButton")];
    [toolbar addSubview:history];
    _favorites = [[[NSView alloc] initWithFrame:NSMakeRect(68, 0, 923, 22)] autorelease];
    [_favorites setAutoresizingMask:NSViewWidthSizable];
    [toolbar addSubview:_favorites];
    [self refreshFavorites];

    _tabStrip = [[WKBrowserTabStrip alloc] initWithFrame:NSMakeRect(0, 608, 1000, 24)
        tabView:_tabs target:self];
    [_tabStrip setAutoresizingMask:NSViewWidthSizable | NSViewMinYMargin];
    [content addSubview:_tabStrip];
    [_tabStrip release];

    _status = [[NSTextField alloc] initWithFrame:NSMakeRect(8, 2, 984, 18)];
    [_status setAutoresizingMask:NSViewWidthSizable];
    [_status setEditable:NO];
    [_status setSelectable:NO];
    [_status setBordered:NO];
    [_status setDrawsBackground:NO];
    [_status setFont:[NSFont systemFontOfSize:[NSFont smallSystemFontSize]]];
    [content addSubview:_status];
    [_window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];

    NSArray *arguments = [[NSProcessInfo processInfo] arguments];
    _diagnostics = [arguments containsObject:@"--diagnostics"];
    NSURL *initialURL = _pendingFile;
#ifdef WK_BROWSER_TEST
    if (!initialURL) initialURL = [[NSBundle mainBundle] URLForResource:@"test" withExtension:@"html"];
#endif
    for (NSString *argument in arguments) {
        if ([argument rangeOfString:@"://"].location != NSNotFound) {
            initialURL = [NSURL URLWithString:argument];
            break;
        }
    }
    NSUInteger movieIndex = [arguments indexOfObject:@"--play-movie-file"];
    if (movieIndex != NSNotFound && movieIndex + 1 < [arguments count])
        initialURL = [NSURL fileURLWithPath:[arguments objectAtIndex:movieIndex + 1]];
    [self addTabWithURL:httpsReady ? initialURL : nil select:YES];
    if (!initialURL) [self openLocation:nil];
    if (!httpsReady)
        [_status setStringValue:@"HTTPS initialization failed."];
    if (_diagnostics && [arguments containsObject:@"--inspect-page"]) {
        for (NSNumber *delay in [NSArray arrayWithObjects:@10, @25, @50, @90, @140, nil]) {
            [NSTimer scheduledTimerWithTimeInterval:[delay doubleValue] target:self
                selector:@selector(inspectPage:) userInfo:nil repeats:NO];
        }
    }
#ifdef WK_BROWSER_TEST
    [self runBrowserChecks];
#endif
}

- (void)inspectPage:(NSTimer *)timer
{
    WebView *view = [self selectedView];
    NSString *report = [view stringByEvaluatingJavaScriptFromString:
        @"(function () { var v = document.querySelector('video');"
         " var wasm = null, wasmError = null, webgl2 = false, webgl = false;"
         " try { var bytes = new Uint8Array([0,97,115,109,1,0,0,0,1,5,1,96,0,1,127,3,2,1,0,7,7,1,3,114,117,110,0,0,10,6,1,4,0,65,42,11]);"
         " wasm = new WebAssembly.Instance(new WebAssembly.Module(bytes)).exports.run(); } catch (e) { wasmError = String(e); }"
         " try { webgl2 = !!document.createElement('canvas').getContext('webgl2');"
         " webgl = !!document.createElement('canvas').getContext('webgl'); } catch (e) {}"
         " var demo = null;"
         " if (location.hostname === 'mdn.github.io' && location.pathname === '/webassembly-examples/js-api-examples/index.html') {"
         " if (!window.__wkBenchmarkWasm) {"
         " window.__wkBenchmarkWasm = {state:'fetching'};"
         " fetch('simple.wasm').then(function (response) {"
         " if (!response.ok) throw new Error('HTTP ' + response.status);"
         " return response.arrayBuffer();"
         " }).then(function (bytes) {"
         " return WebAssembly.instantiate(bytes, {my_namespace:{imported_func:function (value) {"
         " window.__wkBenchmarkWasm.value = value;"
         " }}});"
         " }).then(function (result) {"
         " result.instance.exports.exported_func();"
         " window.__wkBenchmarkWasm.state = 'executed';"
         " }).catch(function (error) { window.__wkBenchmarkWasm.state = String(error); }); }"
         " demo = window.__wkBenchmarkWasm;"
         " } else if (location.hostname === 'webassembly.github.io' && location.pathname.indexOf('/wat2wasm/') >= 0) {"
         " var buttons = document.querySelectorAll('button');"
         " for (var i=0; i<buttons.length; i++) {"
         " if (!window.__wkBenchmarkRun && !buttons[i].disabled && buttons[i].textContent.trim() === 'Run') {"
         " window.__wkBenchmarkRun = true; buttons[i].click(); break; } }"
         " var pre = document.querySelectorAll('pre'); demo = Array.prototype.map.call(pre, function (item) {"
         " return item.textContent.trim().slice(0,160); }); }"
         " var layout = null;"
         " if (/(^|\\.)apple\\.com$/.test(location.hostname)) {"
         " var root = document.documentElement, body = document.body;"
         " var main = document.querySelector('main, [role=main]'), nav = document.querySelector('nav, [role=navigation]');"
         " function visibleBox(el) { if (!el) return null; var box = el.getBoundingClientRect();"
         " return {left:Math.round(box.left), top:Math.round(box.top), width:Math.round(box.width), height:Math.round(box.height)}; }"
         " var outside = [];"
         " var viewport = root.clientWidth, scrollWidth = Math.max(root.scrollWidth,body ? body.scrollWidth : 0);"
         " if (scrollWidth > viewport) Array.prototype.some.call(document.querySelectorAll('main *, nav *'), function (item) {"
         " var box = item.getBoundingClientRect(); if (box.width > 80 && box.right > viewport + 16) {"
         " var parents = [];"
         " for (var parent = item.parentElement; parent && parents.length < 4; parent = parent.parentElement)"
         " parents.push({tag:parent.tagName, id:parent.id, name:(parent.getAttribute('class') || '').slice(0,100),"
         " overflow:getComputedStyle(parent).overflowX});"
         " outside.push({tag:item.tagName, id:item.id, src:item.getAttribute('src'),"
         " name:(item.getAttribute('class') || '').slice(0,100), right:Math.round(box.right), parents:parents}); }"
         " return outside.length === 8; });"
         " layout = {viewport:viewport, scrollWidth:scrollWidth,"
         " nav:visibleBox(nav), main:visibleBox(main), outside:outside}; }"
         " return JSON.stringify({ready:document.readyState,t:document.title,"
         " body:document.body && document.body.innerText.replace(/\\s+/g,' ').slice(0,380),"
         " elements:document.getElementsByTagName('*').length, links:document.links.length,"
         " headings:document.querySelectorAll('h1,h2').length, canvas:document.querySelectorAll('canvas').length,"
         " frames:document.querySelectorAll('iframe').length, webgl:webgl, webgl2:webgl2, wasm:wasm, wasmError:wasmError, demo:demo,"
         " resizeObserver:typeof ResizeObserver, intersectionObserver:typeof IntersectionObserver, performanceMark:typeof performance.mark,"
         " youtube:document.querySelectorAll('ytd-app,ytd-watch-flexy,ytd-rich-item-renderer').length,"
         " apple:document.querySelectorAll('main section,nav a').length,"
         " layout:layout,"
         " x:document.querySelectorAll('[data-testid]').length,"
         " video:v && {ready:v.readyState,paused:v.paused,time:v.currentTime,error:v.error && v.error.code}}); })()"];
    NSLog(@"PAGE %@ %@", [view mainFrameURL], report);
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)application
{
    return YES;
}

- (void)webView:(WebView *)sender decidePolicyForNavigationAction:(NSDictionary *)action
    request:(NSURLRequest *)request frame:(WebFrame *)frame decisionListener:(id<WebPolicyDecisionListener>)listener
{
    NSURL *url = [request URL];
    BOOL link = [[action objectForKey:WebActionNavigationTypeKey] intValue] == WebNavigationTypeLinkClicked;
    NSUInteger modifiers = [[action objectForKey:WebActionModifierFlagsKey] unsignedIntegerValue];
    if (link && frame == [sender mainFrame] && isWatDemo([[[frame dataSource] response] URL])
        && [[url absoluteString] hasPrefix:@"data:application/wasm;base64,"]) {
        [listener ignore];
        if ([[url absoluteString] length] > 8 * 1024 * 1024) {
            [_status setStringValue:@"Module is too large to save."];
            return;
        }
        NSData *bytes = [NSData dataWithContentsOfURL:url];
        if (![bytes length]) {
            [_status setStringValue:@"Could not decode the module."];
            return;
        }
        NSSavePanel *panel = [NSSavePanel savePanel];
        if ([panel runModalForDirectory:nil file:@"module.wasm"] == NSOKButton) {
            NSError *error = nil;
            BOOL saved = [bytes writeToFile:[panel filename] options:NSDataWritingAtomic error:&error];
            [_status setStringValue:saved ? @"Module saved." : [error localizedDescription]];
        }
        return;
    }
    if (link && (modifiers & NSCommandKeyMask) && isWebURL(url)) {
        [listener ignore];
        [self addTabWithURL:url select:(modifiers & NSShiftKeyMask) != 0];
    } else
        [listener use];
}

- (void)webView:(WebView *)sender decidePolicyForNewWindowAction:(NSDictionary *)action
    request:(NSURLRequest *)request newFrameName:(NSString *)frameName decisionListener:(id<WebPolicyDecisionListener>)listener
{
    [listener ignore];
    if ([[action objectForKey:WebActionNavigationTypeKey] intValue] == WebNavigationTypeLinkClicked
        && isWebURL([request URL]))
        [self addTabWithURL:[request URL] select:YES];
}

- (void)download:(NSURLDownload *)download decideDestinationWithSuggestedFilename:(NSString *)filename
{
    NSSavePanel *panel = [NSSavePanel savePanel];
    [panel setTitle:@"Save Download"];
    NSString *name = [filename lastPathComponent];
    if ([panel runModalForDirectory:nil file:[name length] ? name : @"Download"] == NSOKButton) {
        [download setDestination:[panel filename] allowOverwrite:YES];
        [_status setStringValue:@"Downloading…"];
    } else
        [download cancel];
}

- (void)downloadDidFinish:(NSURLDownload *)download
{
    [_status setStringValue:@"Download complete"];
}

- (void)download:(NSURLDownload *)download didFailWithError:(NSError *)error
{
    if ([error code] != NSURLErrorCancelled)
        [_status setStringValue:[error localizedDescription]];
}

- (NSWindow *)downloadWindowForAuthenticationSheet:(WebDownload *)download
{
    return _window;
}

- (void)webView:(WebView *)view addMessageToConsole:(NSDictionary *)message
{
    if (_diagnostics && _diagnosticMessages++ < 16)
        NSLog(@"CONSOLE %@:%@ %@", [message objectForKey:@"sourceURL"],
            [message objectForKey:@"lineNumber"], [message objectForKey:@"message"]);
}

- (void)webView:(WebView *)sender didStartProvisionalLoadForFrame:(WebFrame *)frame
{
    if (frame != [sender mainFrame])
        return;
    WKTab *tab = [self tabForView:sender];
    NSString *address = [[[[frame provisionalDataSource] request] URL] absoluteString];
    if ([address length])
        [tab setAddress:address];
    [tab setStatus:@"Loading…"];
    if (tab == [self selectedTab])
        [self updateControls];
    else
        [_tabStrip synchronize];
}

- (void)webView:(WebView *)sender didReceiveTitle:(NSString *)title forFrame:(WebFrame *)frame
{
    if (frame != [sender mainFrame])
        return;
    WKTab *tab = [self tabForView:sender];
    if ([title length])
        [tab setLabel:title];
    [_library updateTitle:title forURL:[NSURL URLWithString:[sender mainFrameURL] ?: @""]];
    if (tab == [self selectedTab])
        [self updateControls];
    else
        [_tabStrip synchronize];
    if (_diagnostics)
        NSLog(@"TITLE %@", title);
}

- (void)visitFinishedInView:(WebView *)view
{
    WKTab *tab = [self tabForView:view];
    NSString *address = [view mainFrameURL];
    if ([address length])
        [tab setAddress:address];
    NSString *title = [view mainFrameTitle];
    [tab setLabel:[title length] ? title : ([[NSURL URLWithString:address ?: @""] host] ?: @"New Tab")];
    [tab setStatus:@""];
    [_library recordVisitToURL:[NSURL URLWithString:address ?: @""] title:title];
    if (tab == [self selectedTab])
        [self updateControls];
    else
        [_tabStrip synchronize];
}

- (void)webView:(WebView *)sender didFinishLoadForFrame:(WebFrame *)frame
{
    if (frame != [sender mainFrame])
        return;
    [self visitFinishedInView:sender];
    NSURL *page = [[[frame dataSource] response] URL];
    if (isWatDemo(page)) {
        NSString *missing = [sender stringByEvaluatingJavaScriptFromString:
            @"document.getElementById('split-grid') && !document.querySelector('#split-grid textarea, #split-grid [contenteditable=true]') ? 'yes' : 'no'"];
        if ([missing isEqualToString:@"yes"]) {
            NSString *path = [[NSBundle mainBundle] pathForResource:@"WKWatEditor" ofType:@"js"];
            NSString *script = path ? [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil] : nil;
            if (script) [sender stringByEvaluatingJavaScriptFromString:script];
        }
    }
    if (_diagnostics)
        NSLog(@"FINISHED %@ %@", [sender mainFrameURL], [sender mainFrameTitle]);
}

- (void)webView:(WebView *)sender didChangeLocationWithinPageForFrame:(WebFrame *)frame
{
    if (frame == [sender mainFrame])
        [self visitFinishedInView:sender];
}

- (void)webView:(WebView *)sender didFailProvisionalLoadWithError:(NSError *)error forFrame:(WebFrame *)frame
{
    if (frame != [sender mainFrame] || [error code] == NSURLErrorCancelled)
        return;
    WKTab *tab = [self tabForView:sender];
    [tab setStatus:[error localizedDescription]];
    if (tab == [self selectedTab])
        [self updateControls];
    if (_diagnostics)
        NSLog(@"FAILED %@", error);
}

- (void)webView:(WebView *)sender didFailLoadWithError:(NSError *)error forFrame:(WebFrame *)frame
{
    [self webView:sender didFailProvisionalLoadWithError:error forFrame:frame];
}

#ifdef WK_BROWSER_TEST
#import "BrowserChecks.inc"
#endif
@end

int main(int argc, char **argv)
{
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSApplication *app = [NSApplication sharedApplication];
    SEL menuTypeSelector = @selector(menuTypeForEvent:);
    if (![NSMenu respondsToSelector:menuTypeSelector])
        class_addMethod(object_getClass([NSMenu class]), menuTypeSelector, (IMP)WKMenuTypeForEvent, "q@:@");
    SEL stateAnimationSelector = NSSelectorFromString(@"_stateAnimationRunning");
    if (![NSButtonCell instancesRespondToSelector:stateAnimationSelector])
        class_addMethod([NSButtonCell class], stateAnimationSelector, (IMP)WKButtonCellStateAnimationRunning, "c@:");
    SEL highlight = NSSelectorFromString(@"_setHighlighted:animated:");
    if (![NSButtonCell instancesRespondToSelector:highlight])
        class_addMethod([NSButtonCell class], highlight, (IMP)WKSetButtonHighlighted, "v@:cc");
    WKBrowser *browser = [[WKBrowser alloc] init];
    [app setDelegate:browser];
    [app run];
    [browser release];
    [pool drain];
    return 0;
}
