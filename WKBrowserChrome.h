#ifndef WK_BROWSER_CHROME_H
#define WK_BROWSER_CHROME_H

#include <math.h>

typedef enum {
    WKBack, WKForward, WKReload, WKStop, WKAdd, WKClose, WKBookmark
} WKChromeIcon;

static NSColor *WKColor(float red, float green, float blue)
{
    return [NSColor colorWithCalibratedRed:red green:green blue:blue alpha:1];
}

static void WKFill(NSRect rect, NSColor *color)
{
    [color set];
    NSRectFill(rect);
}

static void WKFillGradient(NSRect rect, float bottom, float top)
{
    float height = MAX(1, NSHeight(rect) - 1);
    for (float row = 0; row < NSHeight(rect); ++row) {
        float shade = bottom + (top - bottom) * row / height;
        WKFill(NSMakeRect(NSMinX(rect), NSMinY(rect) + row, NSWidth(rect), 1),
            WKColor(shade, shade, shade));
    }
}

static NSImage *WKSafariImage(NSString *name)
{
    NSString *path = [[NSBundle mainBundle] pathForResource:name ofType:@"png" inDirectory:@"Safari505Chrome"];
    return path ? [[[NSImage alloc] initWithContentsOfFile:path] autorelease] : nil;
}

static NSString *WKButtonAsset(WKChromeIcon icon)
{
    switch (icon) {
    case WKBack: return @"NavBackButton";
    case WKForward: return @"NavForwardButton";
    case WKBookmark: return @"AddBookmarkLeftCapButton";
    case WKReload: return @"URLBarReloadButton";
    case WKStop: return @"URLBarStopButton";
    default: return nil;
    }
}

static NSImage *WKIcon(WKChromeIcon icon, BOOL marked)
{
    NSString *asset = WKButtonAsset(icon);
    NSImage *original = asset ? WKSafariImage(asset) : nil;
    if (original) return original;

    NSImage *image = [[[NSImage alloc] initWithSize:NSMakeSize(18, 18)] autorelease];
    [image lockFocus];
    [(marked ? WKColor(0.15, 0.36, 0.54) : WKColor(0.20, 0.23, 0.28)) set];
    NSBezierPath *path = [NSBezierPath bezierPath];
    [path setLineWidth:1.65];
    [path setLineCapStyle:NSRoundLineCapStyle];
    [path setLineJoinStyle:NSRoundLineJoinStyle];
    switch (icon) {
    case WKBack:
    case WKForward: {
        float direction = icon == WKForward ? 1 : -1;
        [path moveToPoint:NSMakePoint(9 - 6 * direction, 9)];
        [path lineToPoint:NSMakePoint(9 + 6 * direction, 9)];
        [path moveToPoint:NSMakePoint(9 + direction, 14)];
        [path lineToPoint:NSMakePoint(9 + 6 * direction, 9)];
        [path lineToPoint:NSMakePoint(9 + direction, 4)];
        break;
    }
    case WKReload:
        [path appendBezierPathWithArcWithCenter:NSMakePoint(9, 9) radius:5.8 startAngle:42 endAngle:329];
        [path moveToPoint:NSMakePoint(15, 15)];
        [path lineToPoint:NSMakePoint(15, 10)];
        [path lineToPoint:NSMakePoint(10, 10)];
        break;
    case WKAdd:
        [path moveToPoint:NSMakePoint(4, 9)];
        [path lineToPoint:NSMakePoint(14, 9)];
        [path moveToPoint:NSMakePoint(9, 4)];
        [path lineToPoint:NSMakePoint(9, 14)];
        break;
    case WKStop:
    case WKClose:
        [path moveToPoint:NSMakePoint(5, 5)];
        [path lineToPoint:NSMakePoint(13, 13)];
        [path moveToPoint:NSMakePoint(5, 13)];
        [path lineToPoint:NSMakePoint(13, 5)];
        break;
    case WKBookmark: {
        int point;
        for (point = 0; point < 10; ++point) {
            float angle = M_PI / 2 + point * M_PI / 5;
            float radius = point % 2 == 0 ? 7.0 : 3.25;
            NSPoint position = NSMakePoint(9 + cos(angle) * radius, 9 + sin(angle) * radius);
            if (point)
                [path lineToPoint:position];
            else
                [path moveToPoint:position];
        }
        [path closePath];
        if (marked)
            [path fill];
        break;
    }
    }
    [path stroke];
    [image unlockFocus];
    return image;
}

static NSButton *WKIconButton(NSRect frame, WKChromeIcon icon, NSString *label, id target, SEL action)
{
    NSButton *button = [[[NSButton alloc] initWithFrame:frame] autorelease];
    [button setTitle:label];
    [button setImage:WKIcon(icon, NO)];
    [button setImagePosition:NSImageOnly];
    [button setButtonType:NSMomentaryChangeButton];
    [button setBordered:NO];
    [button setToolTip:label];
    [button setTarget:target];
    [button setAction:action];
    return button;
}

static NSButton *WKNavigationButton(NSRect frame, WKChromeIcon icon, NSString *label, id target, SEL action)
{
    NSButton *button = WKIconButton(frame, icon, label, target, action);
    NSString *asset = WKButtonAsset(icon);
    NSImage *pressed = WKSafariImage([asset stringByAppendingString:@"Pushed"]);
    if (pressed) [button setAlternateImage:pressed];
    if (!WKSafariImage(asset)) {
        [button setBordered:YES];
        [button setBezelStyle:NSRoundRectBezelStyle];
    }
    return button;
}

@interface WKNavigationBar : NSView
@end

@implementation WKNavigationBar
- (void)drawRect:(NSRect)dirtyRect
{
    NSRect bounds = [self bounds];
    WKFillGradient(bounds, 0.68, 0.77);
}
@end

@interface WKBrowserTabStrip : NSView {
    NSTabView *_tabView;
    NSMutableArray *_buttons;
    NSButton *_newTab;
    NSButton *_closeTab;
}
- (id)initWithFrame:(NSRect)frame tabView:(NSTabView *)tabView target:(id)target;
- (void)synchronize;
@end

@implementation WKBrowserTabStrip
- (id)initWithFrame:(NSRect)frame tabView:(NSTabView *)tabView target:(id)target
{
    self = [super initWithFrame:frame];
    if (self) {
        _tabView = tabView;
        _buttons = [[NSMutableArray alloc] init];
        _newTab = WKIconButton(NSZeroRect, WKAdd, @"New Tab (Command-T)", target, @selector(newTab:));
        _closeTab = WKIconButton(NSZeroRect, WKClose, @"Close Tab (Command-W)", target, @selector(closeTab:));
        [self addSubview:_newTab];
        [self addSubview:_closeTab];
    }
    return self;
}

- (void)dealloc
{
    [_buttons release];
    [super dealloc];
}

- (void)selectTab:(NSButton *)sender
{
    [[self window] makeFirstResponder:nil];
    [_tabView selectTabViewItemAtIndex:[sender tag]];
}

- (void)resizeSubviewsWithOldSize:(NSSize)oldSize
{
    [super resizeSubviewsWithOldSize:oldSize];
    [self synchronize];
}

- (void)synchronize
{
    unsigned long count = [_tabView numberOfTabViewItems];
    [self setHidden:count < 2];
    if ([self superview]) {
        NSRect frame = [_tabView frame];
        frame.size.height = (count < 2 ? NSMaxY([self frame]) : NSMinY([self frame])) - NSMinY(frame);
        if (!NSEqualRects(frame, [_tabView frame])) [_tabView setFrame:frame];
    }
    while ([_buttons count] > count) {
        [[_buttons lastObject] removeFromSuperview];
        [_buttons removeLastObject];
    }
    while ([_buttons count] < count) {
        NSButton *button = [[[NSButton alloc] initWithFrame:NSZeroRect] autorelease];
        [button setBordered:NO];
        [button setButtonType:NSMomentaryChangeButton];
        [button setTarget:self];
        [button setAction:@selector(selectTab:)];
        [self addSubview:button positioned:NSWindowBelow relativeTo:_closeTab];
        [_buttons addObject:button];
    }

    unsigned long selected = [_tabView indexOfTabViewItem:[_tabView selectedTabViewItem]];
    float available = MAX(0, NSWidth([self bounds]) - 30);
    unsigned long visible = MIN(count, (unsigned long)MAX(1, floor(available / 88)));
    float width = visible ? floor(available / visible) : 0;
    unsigned long first = 0;
    if (visible && selected < count && selected >= visible)
        first = MIN(count - visible, selected - visible + 1);
    [_closeTab setHidden:YES];

    NSMutableParagraphStyle *paragraph = [[[NSMutableParagraphStyle alloc] init] autorelease];
    [paragraph setAlignment:NSCenterTextAlignment];
    [paragraph setLineBreakMode:NSLineBreakByTruncatingTail];
    NSDictionary *attributes = [NSDictionary dictionaryWithObjectsAndKeys:
        [NSFont systemFontOfSize:11], NSFontAttributeName,
        WKColor(0.18, 0.24, 0.32), NSForegroundColorAttributeName,
        paragraph, NSParagraphStyleAttributeName, nil];

    unsigned long index;
    for (index = 0; index < count; ++index) {
        NSButton *button = [_buttons objectAtIndex:index];
        BOOL shown = index >= first && index < first + visible;
        [button setHidden:!shown];
        if (!shown)
            continue;
        float x = (index - first) * width;
        BOOL active = index == selected;
        NSString *label = [[_tabView tabViewItemAtIndex:index] label];
        [button setTag:index];
        [button setToolTip:label];
        [button setFrame:NSMakeRect(x + 23, 2, width - 46, 20)];
        [button setAttributedTitle:[[[NSAttributedString alloc] initWithString:label attributes:attributes] autorelease]];
        if (active) {
            [_closeTab setFrame:NSMakeRect(x + 3, 2, 20, 20)];
            [_closeTab setHidden:NO];
        }
    }
    [_newTab setFrame:NSMakeRect(NSWidth([self bounds]) - 30, 1, 30, 22)];
    [self setNeedsDisplay:YES];
}

- (void)drawRect:(NSRect)dirtyRect
{
    NSRect bounds = [self bounds];
    WKFillGradient(bounds, 0.68, 0.80);
    unsigned long selected = [_tabView indexOfTabViewItem:[_tabView selectedTabViewItem]];
    for (unsigned long index = 0; index < [_buttons count]; ++index) {
        NSButton *button = [_buttons objectAtIndex:index];
        if (![button isHidden]) {
            NSRect label = [button frame];
            NSRect tab = NSMakeRect(NSMinX(label) - 23, 1, NSWidth(label) + 46, NSHeight(bounds) - 1);
            if (selected == index) {
                WKFillGradient(tab, 0.84, 0.96);
                WKFill(NSMakeRect(NSMinX(tab), NSMinY(tab), NSWidth(tab), 2), WKColor(0.27, 0.45, 0.61));
            }
            WKFill(NSMakeRect(NSMaxX(tab) - 1, 0, 1, NSHeight(bounds)), WKColor(0.39, 0.43, 0.48));
        }
    }
    WKFill(NSMakeRect(0, 0, NSWidth(bounds), 1), WKColor(0.38, 0.42, 0.47));
}
@end

#endif
