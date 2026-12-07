#import <Cocoa/Cocoa.h>

extern NSString *const WKBookmarks;
extern NSString *const WKHistory;

@interface WKBrowserLibrary : NSObject <NSTableViewDataSource, NSTableViewDelegate> {
    NSMutableArray *_bookmarks;
    NSMutableArray *_history;
    NSPanel *_panel;
    NSTableView *_table;
    NSString *_collection;
    id _target;
    SEL _openAction;
}
- (id)initWithTarget:(id)target openAction:(SEL)action;
- (void)addBookmarkForURL:(NSURL *)url title:(NSString *)title;
- (void)recordVisitToURL:(NSURL *)url title:(NSString *)title;
- (void)updateTitle:(NSString *)title forURL:(NSURL *)url;
- (BOOL)isBookmarked:(NSURL *)url;
- (void)showCollection:(NSString *)collection;
- (NSArray *)entriesInCollection:(NSString *)collection;
@end
