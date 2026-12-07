#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
#import "BrowserLibrary.h"
#import "../../WKBrowserChrome.h"

static BOOL WKRegisterHTTPS(void) { return YES; }

@interface WebView (WKTigerStyleSheet)
+ (void)_addUserStyleSheetToGroup:(NSString *)group world:(id)world source:(NSString *)source
    url:(NSURL *)url whitelist:(NSArray *)whitelist blacklist:(NSArray *)blacklist;
@end

@interface NSObject (WKTigerScriptWorld)
+ (id)standardWorld;
@end

static void installTigerHTMLDefaults(void)
{
    static BOOL installed;
    if (installed)
        return;
    Class world = NSClassFromString(@"WebScriptWorld");
    if (![world respondsToSelector:@selector(standardWorld)] ||
        ![WebView respondsToSelector:@selector(_addUserStyleSheetToGroup:world:source:url:whitelist:blacklist:)])
        return;
    [WebView _addUserStyleSheetToGroup:@"WKBrowser" world:[world standardWorld]
        source:@"article,aside,details,figcaption,figure,footer,header,hgroup,main,nav,section,summary{display:block}"
                "template,[hidden],dialog:not([open]){display:none}"
        url:nil whitelist:nil blacklist:nil];
    installed = YES;
}

@interface WebPreferences (WKBrowserExperimentalPreferences)
- (void)setResizeObserverEnabled:(BOOL)enabled;
- (void)setIntersectionObserverEnabled:(BOOL)enabled;
- (void)setUserTimingEnabled:(BOOL)enabled;
@end

static NSString *runtimeResource(NSString *name)
{
    NSString *path = [[NSBundle mainBundle] pathForResource:name ofType:@"js"];
    return path ? [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil] : nil;
}

#import "WKTigerMovieDecoder.h"
#import "WKTigerWatCompiler.h"

@interface WKTigerRuntime : NSObject
- (id)decodeMovie:(NSString *)bytes;
- (NSString *)wasmSource;
- (NSString *)platformSource;
- (NSString *)glSource;
@end

@implementation WKTigerRuntime
+ (BOOL)isSelectorExcludedFromWebScript:(SEL)selector
{
    return selector != @selector(platformSource) && selector != @selector(wasmSource) && selector != @selector(glSource) && selector != @selector(decodeMovie:);
}
+ (BOOL)isKeyExcludedFromWebScript:(const char *)key { return YES; }
+ (NSString *)webScriptNameForSelector:(SEL)selector { return selector == @selector(decodeMovie:) ? @"decodeMovie" : nil; }
- (id)decodeMovie:(NSString *)bytes { return [[[WKTigerMovieDecoder alloc] initWithMovieBytes:bytes] autorelease]; }
- (NSString *)platformSource
{
    static NSString *source;
    if (!source) source = [runtimeResource(@"TigerPlatform") copy];
    return source;
}
- (NSString *)wasmSource
{
    static NSString *source;
    if (!source) source = [runtimeResource(@"TigerWebAssembly") copy];
    return source;
}
- (NSString *)glSource { return runtimeResource(@"TigerWebGL"); }
@end

@interface WebView (WKPluginLookup)
- (void)_setCustomHTMLTokenizerChunkSize:(int)size;
- (void)_setCustomHTMLTokenizerTimeDelay:(double)seconds;
- (void)setScriptDebugDelegate:(id)delegate;
- (id)_pluginForMIMEType:(NSString *)mimeType;
- (id)_pluginForExtension:(NSString *)extension;
@end

@interface NSObject (WKMoviePackage)
+ (id)pluginWithPath:(NSString *)path;
@end

@interface WKTigerWebView : WebView
@end

@implementation WKTigerWebView
- (id)_pluginForMIMEType:(NSString *)mimeType
{
    if (![mimeType isEqualToString:@"video/quicktime"] && ![mimeType isEqualToString:@"video/mp4"])
        return nil;
    static id moviePackage;
    if (!moviePackage) {
        NSString *path = [[NSBundle mainBundle] pathForResource:@"QuickTime Plugin" ofType:@"webplugin"];
        if (path)
            moviePackage = [[NSClassFromString(@"WebBasePluginPackage") pluginWithPath:path] retain];
    }
    return moviePackage;
}
- (id)_pluginForExtension:(NSString *)extension
{
    NSString *ext = [extension lowercaseString];
    if ([ext isEqualToString:@"mp4"] || [ext isEqualToString:@"m4v"] || [ext isEqualToString:@"mov"])
        return [self _pluginForMIMEType:@"video/quicktime"];
    return nil;
}
- (BOOL)_isMIMETypeRegisteredAsPlugin:(NSString *)mimeType
{
    return [self _pluginForMIMEType:mimeType] != nil;
}
@end

@interface WKTab : NSTabViewItem {
    NSString *_address;
    NSString *_status;
}
- (NSString *)address;
- (void)setAddress:(NSString *)address;
- (NSString *)status;
- (void)setStatus:(NSString *)status;
@end

@implementation WKTab
- (NSString *)address { return _address; }
- (void)setAddress:(NSString *)address
{
    NSString *value = [address copy];
    [_address release];
    _address = value;
}
- (NSString *)status { return _status; }
- (void)setStatus:(NSString *)status
{
    NSString *value = [status copy];
    [_status release];
    _status = value;
}
- (void)dealloc
{
    [_address release];
    [_status release];
    [super dealloc];
}
@end

@interface WKBrowser : NSObject {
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
    NSPanel *_findPanel;
    NSTextField *_findField;
    unsigned int _diagnosticMessages;
    NSMutableArray *_scriptJobs;
    BOOL _insertingTranslation;
    NSURL *_pendingFile;
    BOOL _diagnostics;
}
- (void)refreshFavorites;
- (void)openLocation:(id)sender;
@end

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

static NSString *currentAddress(WebView *view)
{
    return [[[[[view mainFrame] dataSource] request] URL] absoluteString];
}

static NSString *currentTitle(WebView *view)
{
    return [[[view mainFrame] dataSource] pageTitle];
}

@implementation WKBrowser

- (WKTab *)selectedTab { return (WKTab *)[_tabs selectedTabViewItem]; }
- (WebView *)selectedView { return (WebView *)[[self selectedTab] view]; }

- (WKTab *)tabForView:(WebView *)view
{
    NSEnumerator *tabs = [[_tabs tabViewItems] objectEnumerator];
    WKTab *tab;
    while ((tab = [tabs nextObject])) {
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
    WebFrame *frame = [view mainFrame];
    BOOL loading = [[frame provisionalDataSource] isLoading] || [[frame dataSource] isLoading];
    if (_reloadShowsStop != loading) {
        _reloadShowsStop = loading;
        [_reload setImage:WKIcon(loading ? WKStop : WKReload, NO)];
        [_reload setToolTip:loading ? @"Stop Loading" : @"Reload"];
        [_reload setAction:loading ? @selector(stop:) : @selector(reload:)];
    }
    NSURL *url = [NSURL URLWithString:currentAddress(view) ?: @""];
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
    WebView *view = [[[WKTigerWebView alloc] initWithFrame:[_tabs contentRect] frameName:nil
        groupName:@"WKBrowser"] autorelease];
    installTigerHTMLDefaults();
    [view setFrameLoadDelegate:self];
    [view setPolicyDelegate:self];
    [view setScriptDebugDelegate:self];
    [view setDownloadDelegate:self];
    if (_diagnostics)
        [view setUIDelegate:self];
    [view setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable];
    // Give the Tiger event loop opportunities to handle input during HTML parsing.
    if ([view respondsToSelector:@selector(_setCustomHTMLTokenizerTimeDelay:)] &&
        [view respondsToSelector:@selector(_setCustomHTMLTokenizerChunkSize:)]) {
        [view _setCustomHTMLTokenizerChunkSize:128];
        [view _setCustomHTMLTokenizerTimeDelay:0.016];
    }
    WebPreferences *preferences = [view preferences];
    [preferences setPlugInsEnabled:YES];
    [preferences setJavaEnabled:NO];
    if ([preferences respondsToSelector:@selector(setResizeObserverEnabled:)])
        [preferences setResizeObserverEnabled:YES];
    if ([preferences respondsToSelector:@selector(setIntersectionObserverEnabled:)])
        [preferences setIntersectionObserverEnabled:YES];
    if ([preferences respondsToSelector:@selector(setUserTimingEnabled:)])
        [preferences setUserTimingEnabled:YES];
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
    NSURL *url = [NSURL URLWithString:currentAddress(view) ?: @""];
    if (!isWebURL(url))
        return;
    [_library addBookmarkForURL:url title:currentTitle(view)];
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

- (void)findTextForward:(BOOL)forward
{
    if ([_lastSearch length]) {
        BOOL found = [[self selectedView] searchFor:_lastSearch direction:forward caseSensitive:NO wrap:YES];
        [[self selectedTab] setStatus:found ? @"" : @"Text not found"];
        [_status setStringValue:[[self selectedTab] status]];
    }
}

- (void)findNext:(id)sender { [self findTextForward:YES]; }
- (void)findPrevious:(id)sender { [self findTextForward:NO]; }

- (void)finishFindPanel:(id)sender
{
    [_findPanel orderOut:nil];
    [_window makeKeyAndOrderFront:nil];
    if ([sender tag] == NSOKButton) {
        [_lastSearch release];
        _lastSearch = [[_findField stringValue] copy];
        [self findNext:nil];
    }
}

- (void)prepareFindPanel
{
    NSPanel *panel = [[NSPanel alloc] initWithContentRect:NSMakeRect(0, 0, 350, 92)
        styleMask:NSTitledWindowMask backing:NSBackingStoreBuffered defer:NO];
    _findPanel = panel;
    [panel setTitle:@"Find on Page"];
    NSTextField *field = [[[NSTextField alloc] initWithFrame:NSMakeRect(16, 52, 318, 23)] autorelease];
    _findField = field;
    [[panel contentView] addSubview:field];
    int index;
    for (index = 0; index < 2; ++index) {
        BOOL accept = index == 1;
        NSButton *button = [[[NSButton alloc] initWithFrame:NSMakeRect(156 + index * 90, 11, 88, 32)] autorelease];
        [button setBezelStyle:NSRoundedBezelStyle];
        [button setTitle:accept ? @"Find" : @"Cancel"];
        [button setTag:accept ? NSOKButton : NSCancelButton];
        [button setKeyEquivalent:accept ? @"\r" : @"\033"];
        [button setTarget:self];
        [button setAction:@selector(finishFindPanel:)];
        [[panel contentView] addSubview:button];
        if (accept)
            [panel setDefaultButtonCell:[button cell]];
    }
    [panel setInitialFirstResponder:field];
}

- (void)findInPage:(id)sender
{
    NSPanel *panel = _findPanel;
    [_findField setStringValue:_lastSearch ?: @""];
    NSRect parent = [_window frame];
    NSRect frame = [panel frame];
    [panel setFrameOrigin:NSMakePoint(NSMidX(parent) - NSWidth(frame) / 2, NSMidY(parent) - NSHeight(frame) / 2)];
    [panel makeKeyAndOrderFront:nil];
    [_findField selectText:nil];
    [panel display];
    [panel flushWindow];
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
        NSEnumerator *tabs = [[_tabs tabViewItems] objectEnumerator];
    WKTab *tab;
    while ((tab = [tabs nextObject])) {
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
    int baseCount = bookmarks ? 2 : 1;
    while ([menu numberOfItems] > baseCount)
        [menu removeItemAtIndex:[menu numberOfItems] - 1];
    NSArray *entries = [_library entriesInCollection:bookmarks ? WKBookmarks : WKHistory];
    if ([entries count])
        [menu addItem:[NSMenuItem separatorItem]];
    for (unsigned int index = 0; index < MIN([entries count], 15); ++index) {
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
    addCommand(file, @"Open Location...", self, @selector(openLocation:), @"l");
    addCommand(file, @"Open File...", self, @selector(openFile:), @"o");
    addCommand(file, @"Close Tab", self, @selector(closeTab:), @"w");
    addCommand(file, @"Reopen Closed Tab", self, @selector(reopenTab:), @"T");

    NSMenu *edit = addMenu(menu, @"Edit");
    addCommand(edit, @"Undo", nil, @selector(undo:), @"z");
    addCommand(edit, @"Redo", nil, @selector(redo:), @"Z");
    [edit addItem:[NSMenuItem separatorItem]];
    addCommand(edit, @"Cut", nil, @selector(cut:), @"x");
    addCommand(edit, @"Copy", nil, @selector(copy:), @"c");
    addCommand(edit, @"Paste", nil, @selector(paste:), @"v");
    addCommand(edit, @"Select All", nil, @selector(selectAll:), @"a");
    [edit addItem:[NSMenuItem separatorItem]];
    addCommand(edit, @"Find on Page...", self, @selector(findInPage:), @"f");
    addCommand(edit, @"Find Next", self, @selector(findNext:), @"g");
    addCommand(edit, @"Find Previous", self, @selector(findPrevious:), @"G");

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
    [[_address cell] setScrollable:YES];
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
    NSString *fixture = [[NSBundle mainBundle] pathForResource:@"test" ofType:@"html"];
    if (!initialURL && fixture) initialURL = [NSURL fileURLWithPath:fixture];
#endif
    NSEnumerator *argumentIterator = [arguments objectEnumerator];
    NSString *argument;
    while ((argument = [argumentIterator nextObject])) {
        if ([argument rangeOfString:@"://"].location != NSNotFound) {
            initialURL = [NSURL URLWithString:argument];
            break;
        }
    }
    unsigned int movieIndex = [arguments indexOfObject:@"--play-movie-file"];
    if (movieIndex != NSNotFound && movieIndex + 1 < [arguments count])
        initialURL = [NSURL fileURLWithPath:[arguments objectAtIndex:movieIndex + 1]];
    [self prepareFindPanel];
    [self addTabWithURL:httpsReady ? initialURL : nil select:YES];
    if (!initialURL) [self openLocation:nil];
    if (!httpsReady)
        [_status setStringValue:@"HTTPS initialization failed."];
    if (_diagnostics && [arguments containsObject:@"--inspect-page"]) {
        static const NSTimeInterval delays[] = { 10, 25, 50, 90, 140 };
        unsigned int index;
        for (index = 0; index < sizeof(delays) / sizeof(delays[0]); ++index) {
            [NSTimer scheduledTimerWithTimeInterval:delays[index] target:self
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
#if __MAC_OS_X_VERSION_MIN_REQUIRED < 1050
    NSString *report = [view stringByEvaluatingJavaScriptFromString:
        @"(function () {"
         " var videos = document.getElementsByTagName('video');"
         " var canvas = document.createElement('canvas'); canvas.width=canvas.height=8;"
         " function supportsContext(name) {"
         "   try { return !!(canvas.getContext && canvas.getContext(name)); }"
         "   catch (error) { return false; }"
         " }"
         " var video = videos[0];"
         " var body = document.body;"
         " return 'title=' + document.title + ' links=' + document.links.length"
         "   + ' body=' + (body ? body.innerText.replace(/\\s+/g, ' ').slice(0,160) : '')"
         "   + ' canvas=' + document.getElementsByTagName('canvas').length"
         "   + ' webgl=' + supportsContext('webgl')"
         "   + ' webgl2=' + supportsContext('webgl2')"
         "   + ' videos=' + videos.length"
         "   + ' videoAPI=' + !!(video && typeof video.play === 'function')"
         "   + ' videoTime=' + (video ? video.currentTime : 'none');"
         "})()"];
#else
    NSString *report = [view stringByEvaluatingJavaScriptFromString:
        @"(function () { var v = document.querySelector('video');"
         " var wasm = null, wasmError = null, webgl2 = false, webgl = false;"
         " try { var bytes = new Uint8Array([0,97,115,109,1,0,0,0,1,5,1,96,0,1,127,3,2,1,0,7,7,1,3,114,117,110,0,0,10,6,1,4,0,65,42,11]);"
         " wasm = new WebAssembly.Instance(new WebAssembly.Module(bytes)).exports.run(); } catch (e) { wasmError = String(e); }"
         " try { webgl2 = !!document.createElement('canvas').getContext('webgl2');"
         " webgl = !!document.createElement('canvas').getContext('webgl'); } catch (e) {}"
         " var demo = null;"
         " if (location.hostname === 'webassembly.github.io' && location.pathname.indexOf('/wat2wasm/') >= 0) {"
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
         " Array.prototype.some.call(document.querySelectorAll('main *, nav *'), function (item) {"
         " var box = item.getBoundingClientRect(); if (box.width > 80 && box.right > root.clientWidth + 16"
         " && root.scrollWidth > root.clientWidth) { outside.push({tag:item.tagName, id:item.id,"
         " name:(item.getAttribute('class') || '').slice(0,100), right:Math.round(box.right)}); }"
         " return outside.length === 8; });"
         " layout = {viewport:root.clientWidth, scrollWidth:Math.max(root.scrollWidth,body ? body.scrollWidth : 0),"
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
#endif
    if ([[[NSProcessInfo processInfo] arguments] containsObject:@"--inspect-styles"]) {
        WebDataSource *dataSource = [[view mainFrame] dataSource];
        NSEnumerator *resources = [[dataSource subresources] objectEnumerator];
        WebResource *resource;
        while ((resource = [resources nextObject])) {
            if ([[[[[resource URL] path] pathExtension] lowercaseString] isEqualToString:@"css"])
                NSLog(@"STYLESHEET %@ %@ %u bytes", [resource URL], [resource MIMEType], (unsigned)[[resource data] length]);
        }
        NSString *layout = [view stringByEvaluatingJavaScriptFromString:
            @"(function () {var result = ['sheets=' + document.styleSheets.length];"
             "var selectors = ['body','header','nav','main','h1'];"
             "for (var i=0; i<selectors.length; i++) {var el=document.querySelector(selectors[i]);"
             "if (!el) continue; var style=getComputedStyle(el,null), box=el.getBoundingClientRect();"
             "result.push(selectors[i]+' '+style.display+' '+style.fontFamily+' y='+Math.round(box.top));}"
             "return result.join(' | ');})()"];
        NSLog(@"LAYOUT %@", layout);
    }
    NSLog(@"PAGE %@ %@", currentAddress(view), report);
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)application
{
    return YES;
}

- (void)webView:(WebView *)sender decidePolicyForNavigationAction:(NSDictionary *)action
    request:(NSURLRequest *)request frame:(WebFrame *)frame decisionListener:(id)listener
{
    NSURL *url = [request URL];
    BOOL link = [[action objectForKey:WebActionNavigationTypeKey] intValue] == WebNavigationTypeLinkClicked;
    unsigned int modifiers = [[action objectForKey:WebActionModifierFlagsKey] unsignedIntValue];
    if (link && (modifiers & NSCommandKeyMask) && isWebURL(url)) {
        [listener ignore];
        [self addTabWithURL:url select:(modifiers & NSShiftKeyMask) != 0];
    } else
        [listener use];
}

- (void)webView:(WebView *)sender decidePolicyForNewWindowAction:(NSDictionary *)action
    request:(NSURLRequest *)request newFrameName:(NSString *)frameName decisionListener:(id)listener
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
        [_status setStringValue:@"Downloading..."];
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

- (void)webView:(WebView *)view failedToParseSource:(NSString *)source
    baseLineNumber:(unsigned)line fromURL:(NSURL *)url withError:(NSError *)error forWebFrame:(WebFrame *)frame
{
    if (_insertingTranslation || [_scriptJobs count] >= 8 || [source length] > 262144)
        return;
    WebDataSource *dataSource = [frame dataSource];
    NSURL *pageURL = [[dataSource response] URL];
    if (![source length] || !url || !pageURL)
        return;
    BOOL external = ![url isEqual:pageURL];
    DOMDocument *document = [frame DOMDocument];
    DOMNodeList *scripts = [document getElementsByTagName:@"script"];
    DOMHTMLScriptElement *original = nil;
    if (external) {
        if (!isWebURL(url) || ![[pageURL scheme] isEqual:[url scheme]]
            || ![[pageURL host] isEqual:[url host]]
            || ([pageURL port] != [url port] && ![[pageURL port] isEqual:[url port]]))
            return;
        WebResource *resource = [dataSource subresourceForURL:url];
        NSString *actual = [[[NSString alloc] initWithData:[resource data] encoding:NSUTF8StringEncoding] autorelease];
        if (![actual isEqualToString:source])
            return;
    }
    for (unsigned i = [scripts length]; i > 0; --i) {
        DOMHTMLScriptElement *candidate = (DOMHTMLScriptElement *)[scripts item:i-1];
        NSString *type = [[candidate getAttribute:@"type"] lowercaseString];
        if ([type length] && ![type isEqualToString:@"text/javascript"] && ![type isEqualToString:@"application/javascript"])
            continue;
        if ([candidate hasAttribute:@"integrity"])
            continue;
        NSString *src = [candidate getAttribute:@"src"];
        if (external ? ([src length] && [[[candidate src] description] isEqualToString:[url absoluteString]])
                     : (![src length] && [[candidate text] isEqualToString:source])) {
            original = candidate;
            break;
        }
    }
    if (!original)
        return;
    // Use normal DOM insertion so document policy controls the translated code.
    if (!_scriptJobs)
        _scriptJobs = [[NSMutableArray alloc] init];
    NSArray *job = [NSArray arrayWithObjects:frame, document, original, source, url, nil];
    [_scriptJobs addObject:job];
    if ([_scriptJobs count] == 1)
        [NSThread detachNewThreadSelector:@selector(compileScriptJob:) toTarget:self withObject:job];
}

- (NSString *)translateScript:(NSString *)source
{
    NSData *sourceData = [source dataUsingEncoding:NSUTF8StringEncoding];
    if (!sourceData || [sourceData length] > 8 * 1024 * 1024)
        return nil;
    NSBundle *bundle = [NSBundle mainBundle];
    NSString *helper = [bundle pathForAuxiliaryExecutable:@"TigerScriptCompiler"];
    NSString *library = [bundle pathForResource:@"TigerScriptCompiler" ofType:@"js"];
    if (!helper || !library)
        return nil;
    NSTask *compiler = [[[NSTask alloc] init] autorelease];
    FILE *stream = tmpfile();
    if (!stream)
        return nil;
    if (fwrite([sourceData bytes], 1, [sourceData length], stream) != [sourceData length] || fseek(stream, 0, SEEK_SET)) {
        fclose(stream);
        return nil;
    }
    NSFileHandle *input = [[[NSFileHandle alloc] initWithFileDescriptor:fileno(stream) closeOnDealloc:NO] autorelease];
    NSPipe *output = [NSPipe pipe];
    [compiler setLaunchPath:helper];
    [compiler setArguments:[NSArray arrayWithObject:library]];
    [compiler setStandardInput:input];
    [compiler setStandardOutput:output];
    NSString *code = nil;
    @try {
        [compiler launch];
        NSData *bytes = [[output fileHandleForReading] readDataToEndOfFile];
        [compiler waitUntilExit];
        if (![compiler terminationStatus])
            code = [[[NSString alloc] initWithData:bytes encoding:NSUTF8StringEncoding] autorelease];
    } @catch (NSException *error) {
        if (_diagnostics)
            NSLog(@"Script compiler failed: %@", [error reason]);
        if ([compiler isRunning])
            [compiler terminate];
    } @finally {
        fclose(stream);
    }
    return code;
}

- (void)compileScriptJob:(NSArray *)job
{
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSString *code = [self translateScript:[job objectAtIndex:3]];
    [self performSelectorOnMainThread:@selector(finishScriptJob:) withObject:(code ? code : @"") waitUntilDone:YES];
    [pool drain];
}

- (void)finishScriptJob:(NSString *)code
{
    NSArray *job = [[[_scriptJobs objectAtIndex:0] retain] autorelease];
    WebFrame *frame = [job objectAtIndex:0];
    DOMDocument *document = [job objectAtIndex:1];
    DOMHTMLScriptElement *original = [job objectAtIndex:2];
    [_scriptJobs removeObjectAtIndex:0];
    while ([_scriptJobs count]) {
        NSArray *next = [_scriptJobs objectAtIndex:0];
        if ([[next objectAtIndex:0] DOMDocument] == [next objectAtIndex:1]) {
            [NSThread detachNewThreadSelector:@selector(compileScriptJob:) toTarget:self withObject:next];
            break;
        }
        [_scriptJobs removeObjectAtIndex:0];
    }
    if ([frame DOMDocument] != document || ![original parentNode] || [original ownerDocument] != document ||
        ![code length] || [code isEqualToString:[job objectAtIndex:3]])
        return;
    DOMHTMLScriptElement *replacement = (DOMHTMLScriptElement *)[document createElement:@"script"];
    if ([original hasAttribute:@"nonce"])
        [replacement setAttribute:@"nonce" :[original getAttribute:@"nonce"]];
    [replacement setText:code];
    _insertingTranslation = YES;
    @try {
        [[original parentNode] insertBefore:replacement :original];
        [[replacement parentNode] removeChild:replacement];
    } @finally {
        _insertingTranslation = NO;
    }
    if (_diagnostics)
        NSLog(@"Translated script at %@", [job objectAtIndex:4]);
}

- (void)webView:(WebView *)sender didClearWindowObject:(WebScriptObject *)window forFrame:(WebFrame *)frame
{
    static NSString *script;
    if (!script)
        script = [runtimeResource(@"TigerRuntime") copy];
    if (script) {
        [window setValue:[[[WKTigerRuntime alloc] init] autorelease] forKey:@"wkTigerRuntime"];
        [window evaluateWebScript:script];
    }
}

- (void)webView:(WebView *)sender didStartProvisionalLoadForFrame:(WebFrame *)frame
{
    if (frame != [sender mainFrame])
        return;
    WKTab *tab = [self tabForView:sender];
    NSString *address = [[[[frame provisionalDataSource] request] URL] absoluteString];
    if ([address length])
        [tab setAddress:address];
    [tab setStatus:@"Loading..."];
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
    [_library updateTitle:title forURL:[NSURL URLWithString:currentAddress(sender) ?: @""]];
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
    NSString *address = currentAddress(view);
    if ([address length])
        [tab setAddress:address];
    NSString *title = currentTitle(view);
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
    NSURL *url = [[[frame dataSource] response] URL];
    if ([[url scheme] isEqualToString:@"https"] && ![url port] &&
        [[url host] isEqualToString:@"webassembly.github.io"] &&
        [[[url path] stringByStandardizingPath] isEqualToString:@"/wabt/demo/wat2wasm"]) {
        WebScriptObject *window = [sender windowScriptObject];
        NSString *editor = runtimeResource(@"TigerWatEditor");
        if (editor && [[NSBundle mainBundle] pathForAuxiliaryExecutable:@"wat2wasm"]) {
            [window setValue:[[[WKTigerWatCompiler alloc] init] autorelease] forKey:@"wkWatCompiler"];
            [window evaluateWebScript:editor];
        }
    }
    [self visitFinishedInView:sender];
    if (_diagnostics)
        NSLog(@"FINISHED %@ %@", currentAddress(sender), currentTitle(sender));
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
    WKBrowser *browser = [[WKBrowser alloc] init];
    [app setDelegate:browser];
    [app run];
    [browser release];
    [pool release];
    return 0;
}
