#import "BrowserLibrary.h"

NSString *const WKBookmarks = @"Bookmarks";
NSString *const WKHistory = @"History";

static BOOL isWebURL(NSURL *url)
{
    NSString *scheme = [[url scheme] lowercaseString];
    return [url host] && ([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]);
}

static NSMutableArray *loadEntries(NSString *key)
{
    NSMutableArray *entries = [[NSMutableArray alloc] init];
    NSEnumerator *storedEntries = [[[NSUserDefaults standardUserDefaults] arrayForKey:key] objectEnumerator];
    id entry;
    while ((entry = [storedEntries nextObject])) {
        if (![entry isKindOfClass:[NSDictionary class]])
            continue;
        id title = [entry objectForKey:@"title"];
        id address = [entry objectForKey:@"url"];
        if ([title isKindOfClass:[NSString class]] && [address isKindOfClass:[NSString class]]
            && isWebURL([NSURL URLWithString:address]))
            [entries addObject:entry];
    }
    return entries;
}

@implementation WKBrowserLibrary

- (id)initWithTarget:(id)target openAction:(SEL)action
{
    self = [super init];
    if (self) {
        _bookmarks = loadEntries(WKBookmarks);
        _history = loadEntries(WKHistory);
        _target = target;
        _openAction = action;
    }
    return self;
}

- (void)dealloc
{
    [_bookmarks release];
    [_history release];
    [_table release];
    [_panel release];
    [super dealloc];
}

- (NSMutableArray *)mutableEntriesInCollection:(NSString *)collection
{
    return [collection isEqualToString:WKBookmarks] ? _bookmarks : _history;
}

- (NSArray *)entriesInCollection:(NSString *)collection
{
    return [self mutableEntriesInCollection:collection];
}

- (void)saveCollection:(NSString *)collection
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setObject:[self entriesInCollection:collection] forKey:collection];
    [defaults synchronize];
    if ([_collection isEqualToString:collection])
        [_table reloadData];
}

- (unsigned int)indexOfURL:(NSURL *)url inEntries:(NSArray *)entries
{
    NSString *address = [url absoluteString];
    for (unsigned int index = 0; index < [entries count]; ++index) {
        if ([[[entries objectAtIndex:index] objectForKey:@"url"] isEqualToString:address])
            return index;
    }
    return NSNotFound;
}

- (BOOL)isBookmarked:(NSURL *)url
{
    return [self indexOfURL:url inEntries:_bookmarks] != NSNotFound;
}

- (void)addURL:(NSURL *)url title:(NSString *)title collection:(NSString *)collection
{
    if (!isWebURL(url))
        return;
    NSMutableArray *entries = [self mutableEntriesInCollection:collection];
    unsigned int existing = [self indexOfURL:url inEntries:entries];
    if (existing != NSNotFound)
        [entries removeObjectAtIndex:existing];
    NSString *address = [url absoluteString];
    NSDictionary *entry = [NSDictionary dictionaryWithObjectsAndKeys:address, @"url",
        [title length] ? title : address, @"title", [NSDate date], @"date", nil];
    [entries insertObject:entry atIndex:0];
    if ([collection isEqualToString:WKHistory] && [entries count] > 1000)
        [entries removeLastObject];
    [self saveCollection:collection];
}

- (void)addBookmarkForURL:(NSURL *)url title:(NSString *)title
{
    [self addURL:url title:title collection:WKBookmarks];
}

- (void)recordVisitToURL:(NSURL *)url title:(NSString *)title
{
    [self addURL:url title:title collection:WKHistory];
}

- (void)updateTitle:(NSString *)title forURL:(NSURL *)url
{
    if (![title length])
        return;
    unsigned int index = [self indexOfURL:url inEntries:_history];
    if (index == NSNotFound)
        return;
    NSDictionary *entry = [_history objectAtIndex:index];
    if ([[entry objectForKey:@"title"] isEqualToString:title])
        return;
    NSMutableDictionary *updated = [[entry mutableCopy] autorelease];
    [updated setObject:title forKey:@"title"];
    [_history replaceObjectAtIndex:index withObject:updated];
    [self saveCollection:WKHistory];
}

- (void)changeCollection:(id)sender
{
    _collection = [sender indexOfSelectedItem] == 0 ? WKBookmarks : WKHistory;
    [_table deselectAll:nil];
    [_table reloadData];
}

- (void)showCollection:(NSString *)collection
{
    if (!_panel) {
        _panel = [[NSPanel alloc] initWithContentRect:NSMakeRect(170, 170, 680, 375)
            styleMask:NSTitledWindowMask | NSClosableWindowMask | NSResizableWindowMask
            backing:NSBackingStoreBuffered defer:NO];
        [_panel setTitle:@"Bookmarks and History"];
        [_panel setReleasedWhenClosed:NO];
        [_panel setMinSize:NSMakeSize(470, 220)];
        NSView *content = [_panel contentView];
        NSPopUpButton *picker = [[[NSPopUpButton alloc] initWithFrame:NSMakeRect(11, 335, 140, 28)
            pullsDown:NO] autorelease];
        [picker addItemsWithTitles:[NSArray arrayWithObjects:WKBookmarks, WKHistory, nil]];
        [picker setTag:1];
        [picker setTarget:self];
        [picker setAction:@selector(changeCollection:)];
        [picker setAutoresizingMask:NSViewMinYMargin];
        [content addSubview:picker];

        NSScrollView *scroll = [[[NSScrollView alloc] initWithFrame:NSMakeRect(12, 47, 656, 282)] autorelease];
        [scroll setHasVerticalScroller:YES];
        [scroll setBorderType:NSBezelBorder];
        [scroll setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable];
        _table = [[NSTableView alloc] initWithFrame:[scroll bounds]];
        NSTableColumn *title = [[[NSTableColumn alloc] initWithIdentifier:@"title"] autorelease];
        [[title headerCell] setStringValue:@"Title"];
        [title setWidth:250];
        [title setEditable:NO];
        [_table addTableColumn:title];
        NSTableColumn *url = [[[NSTableColumn alloc] initWithIdentifier:@"url"] autorelease];
        [[url headerCell] setStringValue:@"Address"];
        [url setWidth:382];
        [url setEditable:NO];
        [_table addTableColumn:url];
        [_table setColumnAutoresizingStyle:NSTableViewUniformColumnAutoresizingStyle];
        [_table setDataSource:self];
        [_table setDelegate:self];
        [_table setTarget:self];
        [_table setDoubleAction:@selector(openSelected:)];
        [scroll setDocumentView:_table];
        [content addSubview:scroll];

        NSArray *titles = [NSArray arrayWithObjects:@"Open", @"Remove", nil];
        for (unsigned int index = 0; index < [titles count]; ++index) {
            NSButton *button = [[[NSButton alloc]
                initWithFrame:NSMakeRect(10 + (84 * index), 10, 80, 28)] autorelease];
            [button setTitle:[titles objectAtIndex:index]];
            [button setBezelStyle:NSRoundedBezelStyle];
            [button setTarget:self];
            [button setAction:index == 0 ? @selector(openSelected:) : @selector(removeSelected:)];
            [content addSubview:button];
        }
    }
    NSPopUpButton *picker = (NSPopUpButton *)[[_panel contentView] viewWithTag:1];
    [picker selectItemAtIndex:[collection isEqualToString:WKBookmarks] ? 0 : 1];
    [self changeCollection:picker];
    [_panel makeKeyAndOrderFront:nil];
    [_panel makeFirstResponder:_table];
}

- (int)numberOfRowsInTableView:(NSTableView *)tableView
{
    return [[self entriesInCollection:_collection] count];
}

- (id)tableView:(NSTableView *)tableView objectValueForTableColumn:(NSTableColumn *)column row:(int)row
{
    return [[[self entriesInCollection:_collection] objectAtIndex:row] objectForKey:[column identifier]];
}

- (void)openSelected:(id)sender
{
    int selected = [_table selectedRow];
    if (selected < 0)
        return;
    NSURL *url = [NSURL URLWithString:[[[self entriesInCollection:_collection]
        objectAtIndex:selected] objectForKey:@"url"]];
    [_target performSelector:_openAction withObject:url];
    [_panel orderOut:nil];
}

- (void)removeSelected:(id)sender
{
    int selected = [_table selectedRow];
    if (selected < 0)
        return;
    [[self mutableEntriesInCollection:_collection] removeObjectAtIndex:selected];
    [self saveCollection:_collection];
}

@end
