- (void)require:(BOOL)passed named:(NSString *)name
{
    NSLog(@"BROWSER CHECK %@ %@", passed ? @"PASS" : @"FAIL", name);
    if (!passed)
        exit(1);
}

- (BOOL)waitForURL:(NSURL *)url
{
    NSDate *end = [NSDate dateWithTimeIntervalSinceNow:35];
    NSString *address = [url absoluteString];
    do {
        WebView *view = [self selectedView];
        if ([[view mainFrameURL] isEqualToString:address] && ![view isLoading])
            return YES;
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
    } while ([end timeIntervalSinceNow] > 0);
    return NO;
}

- (void)runBrowserChecks
{
    NSArray *arguments = [[NSProcessInfo processInfo] arguments];
    if ([arguments containsObject:@"--check-library-on-restart"]) {
        [self require:[[_library entriesInCollection:WKBookmarks] count] > 0
            && [[_library entriesInCollection:WKHistory] count] >= 2 named:@"bookmarks and history survive relaunch"];
        exit(0);
    }
    if ([arguments containsObject:@"--check-browser"])
        [NSTimer scheduledTimerWithTimeInterval:1 target:self selector:@selector(checkBrowser:) userInfo:nil repeats:NO];
}

- (void)checkBrowser:(NSTimer *)timer
{
    NSURL *first = [NSURL URLWithString:[[self selectedTab] address]];
    NSURL *second = [[NSURL URLWithString:@"/second.html" relativeToURL:first] absoluteURL];
    [self require:[self waitForURL:first] named:@"initial web page loaded"];
    [_bookmark performClick:nil];
    [self require:[_library isBookmarked:first] named:@"Save button adds a bookmark"];
    [self require:[[_library entriesInCollection:WKHistory] count] == 1 named:@"navigation records history"];
    [self menuNeedsUpdate:_bookmarksMenu];
    [self require:[_bookmarksMenu numberOfItems] > 2 named:@"saved bookmark appears in menu"];
    [self showBookmarks:nil];
    [self showHistory:nil];
    [_window makeKeyAndOrderFront:nil];

    [self loadURL:second];
    [self require:[self waitForURL:second] && [[self selectedView] canGoBack] named:@"second page has back history"];
    [self back:nil];
    [self require:[self waitForURL:first] && [[self selectedView] canGoForward] named:@"Back restores first page"];
    [self forward:nil];
    [self require:[self waitForURL:second] named:@"Forward restores second page"];
    [self newTab:nil];
    [self require:[_tabs numberOfTabViewItems] == 2 && ![[_address stringValue] length] named:@"New Tab has independent address"];
    [self loadURL:first];
    [self require:[self waitForURL:first] named:@"second tab loads independently"];
    [self selectPreviousTab:nil];
    [self require:[[[self selectedView] mainFrameURL] isEqualToString:[second absoluteString]] named:@"switching tabs preserves address"];
    [self selectNextTab:nil];
    [self closeTab:nil];
    [self require:[_tabs numberOfTabViewItems] == 1 named:@"Close Tab removes active tab"];
    [self reopenTab:nil];
    [self require:[_tabs numberOfTabViewItems] == 2 && [self waitForURL:first] named:@"Reopen Closed Tab restores address"];
    exit(0);
}
