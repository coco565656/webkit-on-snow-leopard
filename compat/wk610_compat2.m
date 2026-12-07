/* WK610 compat round 2 (build 224): AppKit SPI classes that WebCore's
   scrollbar/scroll code references at link time. On 10.6 the legacy
   scroller path never instantiates the overlay-scroller classes; these
   empty implementations only satisfy the linker. NSServicesRolloverButtonCell
   is likewise only class-referenced. */
#import <AppKit/AppKit.h>

@interface NSScrollerImp : NSObject
@end
@implementation NSScrollerImp
+ (NSMethodSignature *)methodSignatureForSelector:(SEL)sel { NSMethodSignature *sig = [super methodSignatureForSelector:sel]; return sig ? sig : [NSMethodSignature signatureWithObjCTypes:"v@:"]; }
+ (void)forwardInvocation:(NSInvocation *)inv { }
- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel { NSMethodSignature *sig = [super methodSignatureForSelector:sel]; return sig ? sig : [NSMethodSignature signatureWithObjCTypes:"v@:"]; }
- (void)forwardInvocation:(NSInvocation *)inv { }
@end

@interface NSScrollerImpPair : NSObject
@end
@implementation NSScrollerImpPair
+ (NSMethodSignature *)methodSignatureForSelector:(SEL)sel { NSMethodSignature *sig = [super methodSignatureForSelector:sel]; return sig ? sig : [NSMethodSignature signatureWithObjCTypes:"v@:"]; }
+ (void)forwardInvocation:(NSInvocation *)inv { }
- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel { NSMethodSignature *sig = [super methodSignatureForSelector:sel]; return sig ? sig : [NSMethodSignature signatureWithObjCTypes:"v@:"]; }
- (void)forwardInvocation:(NSInvocation *)inv { }
@end

@interface NSServicesRolloverButtonCell : NSButtonCell
@end
@implementation NSServicesRolloverButtonCell
+ (NSMethodSignature *)methodSignatureForSelector:(SEL)sel { NSMethodSignature *sig = [super methodSignatureForSelector:sel]; return sig ? sig : [NSMethodSignature signatureWithObjCTypes:"v@:"]; }
+ (void)forwardInvocation:(NSInvocation *)inv { }
- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel { NSMethodSignature *sig = [super methodSignatureForSelector:sel]; return sig ? sig : [NSMethodSignature signatureWithObjCTypes:"v@:"]; }
- (void)forwardInvocation:(NSInvocation *)inv { }
@end

@interface _NSScrollingMomentumCalculator : NSObject
@end
static NSMutableDictionary *WK610MomentumDestinations;
@implementation _NSScrollingMomentumCalculator
- (id)initWithInitialOrigin:(NSPoint)origin velocity:(NSPoint)velocity documentFrame:(NSRect)frame constrainedClippingOrigin:(NSPoint)clipOrigin clippingSize:(NSSize)clipSize tolerance:(NSSize)tolerance
{
    self = [super init];
    if (self) {
        if (!WK610MomentumDestinations)
            WK610MomentumDestinations = [[NSMutableDictionary alloc] init];
        [WK610MomentumDestinations setObject:[NSValue valueWithPoint:origin] forKey:[NSValue valueWithPointer:self]];
    }
    return self;
}
- (void)calculateToReachDestination { }
- (NSPoint)destinationOrigin
{
    NSValue *v = [WK610MomentumDestinations objectForKey:[NSValue valueWithPointer:self]];
    return v ? [v pointValue] : NSZeroPoint;
}
+ (NSMethodSignature *)methodSignatureForSelector:(SEL)sel { NSMethodSignature *sig = [super methodSignatureForSelector:sel]; return sig ? sig : [NSMethodSignature signatureWithObjCTypes:"v@:"]; }
+ (void)forwardInvocation:(NSInvocation *)inv { }
- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel { NSMethodSignature *sig = [super methodSignatureForSelector:sel]; return sig ? sig : [NSMethodSignature signatureWithObjCTypes:"v@:"]; }
- (void)forwardInvocation:(NSInvocation *)inv { }
@end

@interface _NSScrollingPredominantAxisFilter : NSObject
@end
@implementation _NSScrollingPredominantAxisFilter
- (void)filterInputDelta:(NSPoint)delta timestamp:(double)timestamp outputDelta:(NSPoint *)outputDelta velocity:(NSPoint *)velocity
{
    if (outputDelta) *outputDelta = delta;
    if (velocity) *velocity = NSZeroPoint;
}
- (void)reset { }
+ (NSMethodSignature *)methodSignatureForSelector:(SEL)sel { NSMethodSignature *sig = [super methodSignatureForSelector:sel]; return sig ? sig : [NSMethodSignature signatureWithObjCTypes:"v@:"]; }
+ (void)forwardInvocation:(NSInvocation *)inv { }
- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel { NSMethodSignature *sig = [super methodSignatureForSelector:sel]; return sig ? sig : [NSMethodSignature signatureWithObjCTypes:"v@:"]; }
- (void)forwardInvocation:(NSInvocation *)inv { }
@end

/* WK610 (Stage 3): NSSharingService / NSSharingServicePicker do not exist
   before 10.8. No-op implementations: the picker never shows and the
   service list is always empty, which is the correct 10.6 behavior. */
@interface NSSharingService : NSObject
+ (NSArray *)sharingServicesForItems:(NSArray *)items mask:(NSUInteger)mask;
@end
@implementation NSSharingService
+ (NSArray *)sharingServicesForItems:(NSArray *)items mask:(NSUInteger)mask { return [NSArray array]; }
+ (void)getSharingServicesForItems:(NSArray *)items mask:(NSUInteger)mask completion:(void(^)(NSArray *))completion { if (completion) completion([NSArray array]); }
- (NSString *)title { return nil; }
- (NSImage *)image { return nil; }
- (NSImage *)alternateImage { return nil; }
- (void)performWithItems:(NSArray *)items { }
@end

@interface NSSharingServicePicker : NSObject {
    id _wk610Delegate;
}
@end
@implementation NSSharingServicePicker
- (instancetype)initWithItems:(NSArray *)items { return [super init]; }
- (id)delegate { return _wk610Delegate; }
- (void)setDelegate:(id)delegate { _wk610Delegate = delegate; }
- (void)showRelativeToRect:(NSRect)rect ofView:(NSView *)view preferredEdge:(NSRectEdge)edge { }
- (void)setStyle:(NSInteger)style { }
- (NSInteger)style { return 0; }
- (NSMenu *)menu { return nil; }
- (void)getMenuWithCompletion:(void(^)(NSMenu *))completion { if (completion) completion(nil); }
- (void)hide { }
@end

/* WK610 (Stage 3): -CGContext (10.10+) forwards to the 10.6 graphicsPort. */
@implementation NSGraphicsContext (WK610CGContext)
- (CGContextRef)CGContext { return (CGContextRef)[self graphicsPort]; }
@end

// WK610: 10.7+ rect conversion categories over 10.6 base conversions.
@implementation NSWindow (WK610RectConversion)
- (NSRect)convertRectToScreen:(NSRect)aRect
{
    NSRect result = aRect;
    result.origin = [self convertBaseToScreen:result.origin];
    return result;
}
- (NSRect)convertRectFromScreen:(NSRect)aRect
{
    NSRect result = aRect;
    result.origin = [self convertScreenToBase:result.origin];
    return result;
}
@end

@implementation NSView (WK610RectConversion)
- (NSRect)convertRectToScreen:(NSRect)aRect
{
    NSRect result = [self convertRect:aRect toView:nil];
    if ([self window])
        result.origin = [[self window] convertBaseToScreen:result.origin];
    return result;
}
- (NSRect)convertRectFromScreen:(NSRect)aRect
{
    NSRect result = aRect;
    if ([self window])
        result.origin = [[self window] convertScreenToBase:result.origin];
    return [self convertRect:result fromView:nil];
}
@end

// WK610: NSTextCheckingInsertionPointKey is 10.7+; value is the key name.
NSString * const NSTextCheckingInsertionPointKey = @"NSTextCheckingInsertionPointKey";

// WK610: NSPopUpMenu* option-key constants are modern AppKit SPI; 10.6
// AppKit ignores unknown keys, so the popup takes the standard path.
NSString * const NSPopUpMenuPopupButtonBounds = @"NSPopUpMenuPopupButtonBounds";
NSString * const NSPopUpMenuPopupButtonLabelOffset = @"NSPopUpMenuPopupButtonLabelOffset";
NSString * const NSPopUpMenuPopupButtonSize = @"NSPopUpMenuPopupButtonSize";
NSString * const NSPopUpMenuPopupButtonWidget = @"NSPopUpMenuPopupButtonWidget";

// WK610: WebViewVisualIdentificationOverlay is compiled out of WebCore
// below 10.12; the overlay is a debugging aid, so installing is a no-op.
@interface WebViewVisualIdentificationOverlay : NSObject
+ (void)installForWebViewIfNeeded:(NSView *)view kind:(NSString *)kind deprecated:(BOOL)isDeprecated;
@end
@implementation WebViewVisualIdentificationOverlay
+ (void)installForWebViewIfNeeded:(NSView *)view kind:(NSString *)kind deprecated:(BOOL)isDeprecated
{
    (void)view; (void)kind; (void)isDeprecated;
}
@end
