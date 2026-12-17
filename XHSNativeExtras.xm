//
//  XHSNative
//
//  精简（去广告、直播卡片、弹幕按钮、红点、视频铺满）和几个保存、复制功能。不依赖液态玻璃，各系统都加载，开关都默认关
//
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import "XHSNativeConfig.h"
#import "XHSNativeHeaders.h"
#import "XHSNativeSave.h"

@interface XYIndepHomeFeedDataSource : NSObject
@end

@interface AppDelegate : UIResponder
@end

@interface XYVFDanmakuSwitchButton : UIButton
@end

@interface XYVFDanmuSwitchButton : UIButton
@end

@interface XYPBPhotoBrowser : UIViewController
- (NSArray *)photoURLs;
- (NSInteger)currentImageIndex;
- (NSArray *)userActionsArray;
- (UIButton *)downloadButton;
- (BOOL)imageCircleMask;
@end

@interface XYPBActionCell : UITableViewCell
- (UILabel *)titleLabel;
- (UIImageView *)iconImageView;
- (UIView *)separatorView;
@end

@interface XYPBPhotoUserActions : NSObject <UITableViewDataSource, UITableViewDelegate>
- (UITableView *)tableView;
@end

@interface XYSearchImagePreviewCell : UICollectionViewCell
@end

@interface XYVTNoteContentFooterView : UIView
@end

@interface XYVTBottomBarView : UIView
@end

@interface XYVFGestureView : UIView
@end

@interface XYVideoFeedPlayerView : UIView
- (CALayer *)bottomShadowLayer;
@end

@interface XYNoteContentView : UIView
- (id)text;
- (id)titleText;
@end

static BOOL on(NSString *key) {
    return [XHSNativeConfig.shared isOn:key];
}

static NSString *text(id object, NSString *key) {
    id value = nil;
    @try { value = [object valueForKey:key]; } @catch (NSException *exception) {}
    return [value isKindOfClass:NSString.class] && [value length] ? value : nil;
}

// 小红书自己的轻提示
static void showToast(NSString *message) {
    Class alert = objc_getClass("XYAlert");
    SEL make = @selector(createLightTextItemWithText:);
    id item = [alert respondsToSelector:make] ? ((id (*)(id, SEL, id))objc_msgSend)(alert, make, message) : nil;
    if ([item respondsToSelector:@selector(show)]) ((void (*)(id, SEL))objc_msgSend)(item, @selector(show));
}

#pragma mark - 首页信息流

// 首页信息流每次拿到数据都经过 validateModels: 筛一遍。直播卡就是带 liveId 的普通笔记，广告是 isAds
%hook XYIndepHomeFeedDataSource

- (NSArray *)validateModels:(NSArray *)models {
    NSArray *result = %orig;
    BOOL ads = on(kXHSNativeRemoveAds), live = on(kXHSNativeRemoveLive);
    if ((!ads && !live) || ![result isKindOfClass:NSArray.class]) return result;
    NSMutableArray *kept = [NSMutableArray arrayWithCapacity:result.count];
    for (id model in result) {
        BOOL isAds = NO;
        @try { isAds = [[model valueForKey:@"isAds"] boolValue]; } @catch (NSException *exception) {}
        if (ads && isAds) continue;
        if (live && text(model, @"liveId")) continue;
        [kept addObject:model];
    }
    return kept;
}

// 广告是事后插到第 2、6 位的
- (void)insert2PostionAd {
    if (!on(kXHSNativeRemoveAds)) %orig;
}

- (void)insert2Remove6Ad {
    if (!on(kXHSNativeRemoveAds)) %orig;
}

- (void)realPerfomSecondPositionAdAction {
    if (!on(kXHSNativeRemoveAds)) %orig;
}

%end

// 开屏广告
%hook AppDelegate

- (BOOL)openAppCanShowSplash {
    return on(kXHSNativeRemoveAds) ? NO : %orig;
}

%end

#pragma mark - 红点

// 首页顶栏频道上的角标，下标按显示着的频道算。只拦「关注」那一格
static BOOL isFollowChannel(UIView *bar, NSUInteger index) {
    UIResponder *home = bar;
    while (home && ![home isKindOfClass:objc_getClass("XYMHomeViewController")]) home = home.nextResponder;
    NSArray *children = [[(XYMHomeViewController *)home dataSource] childViewModels];
    if (index >= children.count || ![children[index] respondsToSelector:@selector(childVCPageName)]) return NO;
    return [children[index] childVCPageName] == 0;
}

%hook XYMHomeNaviBar

- (void)showDotBadgeAt:(NSUInteger)index {
    if (!on(kXHSNativeHideFollowDot) || !isFollowChannel(self, index)) %orig;
}

- (void)showNumBadgeAt:(NSUInteger)index num:(NSInteger)num {
    if (!on(kXHSNativeHideFollowDot) || !isFollowChannel(self, index)) %orig;
}

- (void)showNumPlusBadgeAt:(NSUInteger)index num:(NSInteger)num {
    if (!on(kXHSNativeHideFollowDot) || !isFollowChannel(self, index)) %orig;
}

- (void)showTextBadgeAt:(NSUInteger)index text:(NSString *)value {
    if (!on(kXHSNativeHideFollowDot) || !isFollowChannel(self, index)) %orig;
}

%end

// 底栏「消息」的角标。按名字设的那条在 XHSNative.xm 的 showBadgeWithValue:forTabBarId: 里拦
%hook XYPHHomeTabbarController

- (void)updateMessageBadge {
    if (!on(kXHSNativeHideMessageBadge)) return %orig;
    [self removeBadgeForTabBarId:@"message"];
}

- (void)syncMsgTabBadgeOnBg {
    if (!on(kXHSNativeHideMessageBadge)) %orig;
}

%end

#pragma mark - 视频页

// 弹幕按钮有两套（新旧样式），都按零尺寸处理，所在的那一排会自己收拢
%hook XYVFDanmakuSwitchButton

- (CGSize)intrinsicContentSize {
    return on(kXHSNativeHideDanmaku) ? CGSizeZero : %orig;
}

- (void)layoutSubviews {
    %orig;
    if (on(kXHSNativeHideDanmaku) && !self.hidden) self.hidden = YES;
}

%end

%hook XYVFDanmuSwitchButton

- (CGSize)intrinsicContentSize {
    return on(kXHSNativeHideDanmaku) ? CGSizeZero : %orig;
}

- (void)layoutSubviews {
    %orig;
    if (on(kXHSNativeHideDanmaku) && !self.hidden) self.hidden = YES;
}

%end

// 视频页最底下轮播「相关搜索」「热点」关键词的那条，藏掉
%hook XYVTBottomBarView

- (void)layoutSubviews {
    %orig;
    UIView *view = self;
    BOOL hide = on(kXHSNativeHideVideoSearchBar);
    if (view.hidden != hide) view.hidden = hide;
}

%end

// 视频页的播放器容器底部让出了一截给原来的互动栏（VideoFeedPlayerView.bottom == VFGestureView.bottom - 78），
// 互动栏悬浮后那截就是黑块。把这段让位收回来，原本铺满旧高度的画面按比例放大到整屏，横屏这类没铺满的保持原位
static NSLayoutConstraint *findConstraint(UIView *holder, UIView *item, NSLayoutAttribute attribute, BOOL standalone) {
    for (NSLayoutConstraint *constraint in holder.constraints) {
        if (constraint.firstItem == item && constraint.firstAttribute == attribute && (!standalone || !constraint.secondItem)) return constraint;
    }
    return nil;
}

static void fillVideoPlayer(UIView *gesture) {
    static const void *insetKey = &insetKey;
    static const void *centerKey = &centerKey;
    Class playerClass = objc_getClass("XYOldNoteModule.VideoFeedPlayerView");
    Class rotateClass = objc_getClass("XYRotatePlayerView");
    UIView *player = nil;
    for (UIView *view in gesture.subviews) if ([view isKindOfClass:playerClass]) { player = view; break; }
    if (!player) return;

    NSLayoutConstraint *bottom = findConstraint(gesture, player, NSLayoutAttributeBottom, NO);
    if (bottom.secondItem == gesture && bottom.constant < 0) {
        objc_setAssociatedObject(player, insetKey, @(-bottom.constant), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        bottom.constant = 0;
    }
    CGFloat inset = [objc_getAssociatedObject(player, insetKey) doubleValue];
    if (inset <= 0) return;

    UIView *rotate = nil;
    for (UIView *view in player.subviews) if ([view isKindOfClass:rotateClass]) { rotate = view; break; }
    NSLayoutConstraint *width = findConstraint(rotate, rotate, NSLayoutAttributeWidth, YES);
    NSLayoutConstraint *height = findConstraint(rotate, rotate, NSLayoutAttributeHeight, YES);
    NSLayoutConstraint *centerY = findConstraint(player, rotate, NSLayoutAttributeCenterY, NO);
    if (!width || !height || !centerY || height.constant <= 0) return;
    // 上次是自己设的就不再动，App 换视频重设约束后再算一遍
    NSNumber *written = objc_getAssociatedObject(rotate, centerKey);
    if (written && fabs(written.doubleValue - centerY.constant) < 0.5) return;

    CGFloat full = CGRectGetHeight(gesture.bounds);
    if (height.constant >= full - inset - 1) {
        if (height.constant < full) {
            width.constant *= full / height.constant;
            height.constant = full;
        }
        centerY.constant = -full / 2;
    } else {
        centerY.constant -= inset;
    }
    objc_setAssociatedObject(rotate, centerKey, @(centerY.constant), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

%hook XYVFGestureView

- (void)layoutSubviews {
    if (on(kXHSNativeVideoFill)) fillVideoPlayer(self);
    %orig;
}

%end

// 关掉评论区时 App 只重设播放器里的约束，走的是播放器自己的布局，外层不一定跟着布局
%hook XYVideoFeedPlayerView

- (void)layoutSubviews {
    UIView *view = self;
    BOOL fill = on(kXHSNativeVideoFill);
    if (fill && [view.superview isKindOfClass:objc_getClass("XYOldNoteModule.VFGestureView")]) fillVideoPlayer(view.superview);
    %orig;
    // 底部阴影是按旧高度摆的，停在原来的底边，下面新露出来的一截没盖到，看着像一道分界。贴到新的底边
    CALayer *shadow = [view respondsToSelector:@selector(bottomShadowLayer)] ? [self bottomShadowLayer] : nil;
    if (!fill || ![shadow isKindOfClass:CALayer.class]) return;
    CGFloat y = CGRectGetHeight(view.bounds) - CGRectGetHeight(shadow.frame);
    if (fabs(CGRectGetMinY(shadow.frame) - y) < 0.5) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    shadow.frame = CGRectMake(CGRectGetMinX(shadow.frame), y, CGRectGetWidth(shadow.frame), CGRectGetHeight(shadow.frame));
    [CATransaction commit];
}

%end

#pragma mark - 搜索结果无水印

// 搜索结果的大图保存和笔记一样，自己合成水印再写进相册。水印换成 1×1 透明图，相当于不画
%hook XYSearchImagePreviewCell

- (UIImage *)buildWaterMarkImageWith:(UIImage *)watermark aigcImage:(UIImage *)aigcImage baseImage:(UIImage *)baseImage outImage:(id)outImage isHdr:(BOOL)isHdr {
    if (!XHSNativeConfig.shared.isNoWatermarkEnabled) return %orig;
    static UIImage *clear;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat preferredFormat];
        format.opaque = NO;
        clear = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(1, 1) format:format] imageWithActions:^(UIGraphicsImageRendererContext *context) {}];
    });
    return %orig(clear, aigcImage, baseImage, outImage, isHdr);
}

%end

#pragma mark - 浏览量

// 笔记底部的浏览量默认按下发的 visible 显示，这里强制显示。9.55 别人的笔记 viewedCount 都是 0，只对下发了的有用
%hook XYVTNoteContentFooterView

- (double)updateViewerCountWithViewedCount:(long long)viewed preViewCount:(long long)pre noteId:(NSString *)noteId visible:(BOOL)visible {
    return %orig(viewed, pre, noteId, on(kXHSNativeShowViewCount) ? YES : visible);
}

%end

#pragma mark - 解除禁止复制

// 作者关闭复制时，小红书自己的选择复制会弹「不可复制」。不跟它较劲，自己在正文上加长按，复制全文。
// 9.55 起正文的 text/titleText 返回 XYNoteBasic.FlexibleText（不是字符串），纯文本在它的 -text（富文本）的 .string 里
static NSString *plainText(id value) {
    if (!value) return nil;
    if ([value isKindOfClass:NSString.class]) return [value length] ? value : nil;
    if ([value respondsToSelector:@selector(string)]) {          // 直接是富文本
        NSString *string = [value string];
        if ([string isKindOfClass:NSString.class] && string.length) return string;
    }
    if ([value respondsToSelector:@selector(text)]) {            // FlexibleText -> 富文本 -> string
        id inner = [value text];
        if ([inner isKindOfClass:NSString.class]) return [inner length] ? inner : nil;
        if ([inner respondsToSelector:@selector(string)]) {
            NSString *string = [inner string];
            if ([string isKindOfClass:NSString.class] && string.length) return string;
        }
    }
    return nil;
}

@interface XHSNativeCopyHandler : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) XYNoteContentView *view;
@end

@implementation XHSNativeCopyHandler
// 正文默认有系统的文字选择长按，会把我们的长按抢掉。让两者同时识别，这样禁止复制时也能走我们的复制
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    return YES;
}
- (void)longPress:(UILongPressGestureRecognizer *)press {
    if (press.state != UIGestureRecognizerStateBegan || !on(kXHSNativeForceCopy)) return;
    NSString *title = plainText([self.view titleText]);
    NSString *body = plainText([self.view text]);
    NSMutableArray *parts = [NSMutableArray array];
    if (title) [parts addObject:title];
    if (body) [parts addObject:body];
    if (!parts.count) return;
    UIPasteboard.generalPasteboard.string = [parts componentsJoinedByString:@"\n"];
    showToast(@"已复制正文");
}
@end

%hook XYNoteContentView

- (void)didMoveToWindow {
    %orig;
    UIView *view = self;
    static char key;
    if (!view.window || !on(kXHSNativeForceCopy) || objc_getAssociatedObject(self, &key)) return;
    XHSNativeCopyHandler *handler = [XHSNativeCopyHandler new];
    handler.view = (XYNoteContentView *)self;
    UILongPressGestureRecognizer *press = [[UILongPressGestureRecognizer alloc] initWithTarget:handler action:@selector(longPress:)];
    press.minimumPressDuration = 0.5;
    press.delegate = handler;
    [view addGestureRecognizer:press];
    objc_setAssociatedObject(self, &key, handler, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

%end

#pragma mark - 下载后分享

// 评论语音、表情和头像封面都是下载到临时文件，再弹系统分享面板，存哪由用户自己选

// 按文件头判扩展名，分享面板才认得出类型
static NSString *fileExt(NSURL *file, NSString *fallback) {
    NSFileHandle *handle = [NSFileHandle fileHandleForReadingFromURL:file error:nil];
    NSData *data = [handle readDataOfLength:12];
    [handle closeFile];
    if (data.length >= 12) {
        const unsigned char *b = (const unsigned char *)data.bytes;
        if (b[0] == 0xFF && b[1] == 0xD8) return @"jpg";
        if (b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) return @"png";
        if (b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46) return @"gif";
        if (b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50) return @"webp";
    }
    return fallback;
}

static UIViewController *topViewController(void) {
    UIWindow *window = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *candidate in ((UIWindowScene *)scene).windows) {
            if (candidate.isKeyWindow) { window = candidate; break; }
        }
        if (window) break;
    }
    if (!window) window = UIApplication.sharedApplication.windows.firstObject;
    UIViewController *controller = window.rootViewController;
    while (controller.presentedViewController) controller = controller.presentedViewController;
    return controller;
}

// 去掉文件系统不认的字符
static NSString *safeName(NSString *name, NSString *fallback) {
    if (![name isKindOfClass:NSString.class] || !name.length) return fallback;
    NSCharacterSet *illegal = [NSCharacterSet characterSetWithCharactersInString:@"/\\:*?\"<>|\r\n\t"];
    NSString *clean = [[name componentsSeparatedByCharactersInSet:illegal] componentsJoinedByString:@""];
    clean = [clean stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    return clean.length ? clean : fallback;
}

// 文件名是「名字-时间戳」，同一个人会存好几条。voice 存 mp4，图片按文件头定扩展名
static void downloadAndShare(NSString *urlString, BOOL voice, NSString *name) {
    // 有的语音给的是 http 地址，App 传输安全不放行明文请求，换成 https（xhscdn 都支持）
    if ([urlString hasPrefix:@"http://"]) urlString = [@"https://" stringByAppendingString:[urlString substringFromIndex:7]];
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) return;
    NSURLSessionDownloadTask *task = [NSURLSession.sharedSession downloadTaskWithURL:url completionHandler:^(NSURL *location, NSURLResponse *response, NSError *error) {
        NSString *ext = location && !error ? (voice ? @"mp4" : fileExt(location, @"jpg")) : nil;
        NSString *base = [NSString stringWithFormat:@"%@-%lld", safeName(name, voice ? @"小红书语音" : @"小红书图片"), (long long)NSDate.date.timeIntervalSince1970];
        NSURL *destination = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[base stringByAppendingPathExtension:ext ?: @"tmp"]]];
        [NSFileManager.defaultManager removeItemAtURL:destination error:nil];
        BOOL saved = ext && [NSFileManager.defaultManager moveItemAtURL:location toURL:destination error:nil];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!saved) return showToast(@"保存失败");
            UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[destination] applicationActivities:nil];
            UIViewController *top = topViewController();
            share.popoverPresentationController.sourceView = top.view;
            share.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(top.view.bounds), CGRectGetMaxY(top.view.bounds) - 60, 1, 1);
            [top presentViewController:share animated:YES completion:nil];
        });
    }];
    [task resume];
}

#pragma mark - 评论长按面板：保存语音 / 保存表情

// 评论长按弹出的面板是 XYCommentFeedbackPanelController，单 section 的 UITableView。
// 选项本身是一组 Int 枚举（在 Swift 里按值分发），没法往里塞新项，所以在表格最上面插一张卡，cell 借用原生的。
// 被长按评论的数据从 Router 的 destinationWithContext: 里拿：语音走 comment.commentVoice.playInfo.url，
// 表情走 context.commentImageUrl，文件名用评论作者的昵称
@interface XYCommentVoicePlayInfo : NSObject
- (NSString *)url;
@end

@interface XYCommentVoiceInfo : NSObject
- (XYCommentVoicePlayInfo *)playInfo;
@end

// XYPHNoteComment 在 XHSNativeHeaders.h 里已声明，这里只补要用的两个方法
@interface XYPHNoteComment (XHSNativeComment)
- (NSString *)contentTypeEnum;
- (XYCommentVoiceInfo *)commentVoice;
@end

@interface XYCFPRouteContext : NSObject
- (XYPHNoteComment *)comment;
- (NSString *)commentImageUrl;
- (NSString *)commentImageThumbnailUrl;
- (NSString *)nickname;
@end

@interface XYCommentFeedbackPanelController : UIViewController <UITableViewDataSource, UITableViewDelegate>
@end

@interface XYCommentFeecbackCell : UITableViewCell
@end

@interface XYCFPRouter : NSObject
- (id)destinationWithContext:(id)context;
@end

static char kXHSSaveInfoKey;
static char kXHSTopRowKey;
static char kXHSBorrowedKey;   // 借来当保存卡的 cell 上记着被藏掉的子视图，复用回原生行时放出来

// 保存卡放在面板最上面：顶部留白之后插两行，一行保存、一行卡片间空白
static const NSInteger kXHSExtraRows = 2;

typedef NS_ENUM(NSInteger, XHSSaveRow) { XHSSaveRowOriginal, XHSSaveRowSave, XHSSaveRowSpacer };

static NSDictionary *saveInfo(id panel) {
    return objc_getAssociatedObject(panel, &kXHSSaveInfoKey);
}

static NSInteger saveTopRow(id panel) {
    return [objc_getAssociatedObject(panel, &kXHSTopRowKey) integerValue];
}

static XHSSaveRow saveRowKind(id panel, NSIndexPath *indexPath) {
    if (!saveInfo(panel) || !objc_getAssociatedObject(panel, &kXHSTopRowKey)) return XHSSaveRowOriginal;
    NSInteger top = saveTopRow(panel);
    if (indexPath.row == top) return XHSSaveRowSave;
    if (indexPath.row == top + 1) return XHSSaveRowSpacer;
    return XHSSaveRowOriginal;
}

static NSIndexPath *origIndexPath(id panel, NSIndexPath *indexPath) {
    if (!saveInfo(panel) || !objc_getAssociatedObject(panel, &kXHSTopRowKey) || indexPath.row < saveTopRow(panel)) return indexPath;
    return [NSIndexPath indexPathForRow:indexPath.row - kXHSExtraRows inSection:indexPath.section];
}

%hook XYCFPRouter

- (id)destinationWithContext:(id)context {
    id panel = %orig;
    if (!panel) return panel;
    NSDictionary *info = nil;
    @try {
        XYPHNoteComment *comment = [(XYCFPRouteContext *)context comment];
        NSString *nickname = [context respondsToSelector:@selector(nickname)] ? [(XYCFPRouteContext *)context nickname] : nil;
        if (![nickname isKindOfClass:NSString.class]) nickname = @"";
        NSString *type = [comment respondsToSelector:@selector(contentTypeEnum)] ? [comment contentTypeEnum] : nil;
        if (on(kXHSNativeVoiceDownload) && [type isKindOfClass:NSString.class] && [type isEqualToString:@"voice"]) {
            NSString *voiceURL = [[[comment commentVoice] playInfo] url];
            if ([voiceURL isKindOfClass:NSString.class] && voiceURL.length) info = @{@"kind": @"voice", @"url": voiceURL, @"name": nickname};
        }
        if (!info && on(kXHSNativeStickerDownload)) {
            NSString *imageURL = [(XYCFPRouteContext *)context commentImageUrl];
            if (!([imageURL isKindOfClass:NSString.class] && imageURL.length)) imageURL = [(XYCFPRouteContext *)context commentImageThumbnailUrl];
            if ([imageURL isKindOfClass:NSString.class] && imageURL.length) info = @{@"kind": @"image", @"url": imageURL, @"name": nickname};
        }
    } @catch (__unused NSException *exception) {}
    objc_setAssociatedObject(panel, &kXHSSaveInfoKey, info, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return panel;
}

%end

%hook XYCommentFeedbackPanelController

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    NSInteger count = %orig;
    objc_setAssociatedObject(self, &kXHSTopRowKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!saveInfo(self) || count <= 0) return count;
    // 面板第一行是顶部留白（高 8），保存卡插在它后面。先清掉记录再问高度，拿到的是原始行
    CGFloat firstHeight = [self tableView:tableView heightForRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:section]];
    objc_setAssociatedObject(self, &kXHSTopRowKey, @(firstHeight < 30 ? 1 : 0), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return count + kXHSExtraRows;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *info = saveInfo(self);
    switch (saveRowKind(self, indexPath)) {
        case XHSSaveRowSave: {
            BOOL voice = [info[@"kind"] isEqualToString:@"voice"];
            // 不自绘：借第一个真实选项行拿到原生 cell（白底、字体都原生），只改文字、图标，圆角改成四角
            UITableViewCell *cell = %orig(tableView, [NSIndexPath indexPathForRow:saveTopRow(self) inSection:indexPath.section]);
            UIImageSymbolConfiguration *config = [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightRegular];
            UIImage *image = [[UIImage systemImageNamed:(voice ? @"waveform" : @"face.smiling") withConfiguration:config] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
            NSMutableArray *hidden = [NSMutableArray array];
            for (UIView *sub in cell.contentView.subviews) {
                if ([sub isKindOfClass:UILabel.class]) {
                    ((UILabel *)sub).text = voice ? @"保存语音" : @"保存表情";
                } else if ([sub isKindOfClass:UIImageView.class] && CGRectGetMinX(sub.frame) < 60) {
                    UIImageView *iconView = (UIImageView *)sub;      // 左侧图标，跟文字同色
                    iconView.image = image;
                    iconView.tintColor = UIColor.labelColor;
                } else if (!sub.hidden) {
                    sub.hidden = YES;                                // 右侧箭头、底部分隔线藏掉
                    [hidden addObject:sub];
                }
            }
            NSArray *previous = objc_getAssociatedObject(cell, &kXHSBorrowedKey);
            objc_setAssociatedObject(cell, &kXHSBorrowedKey, [hidden arrayByAddingObjectsFromArray:previous ?: @[]], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            return cell;
        }
        case XHSSaveRowSpacer: {
            // 卡片之间的空白，借顶部留白那行的 cell
            if (saveTopRow(self) > 0) return %orig(tableView, [NSIndexPath indexPathForRow:0 inSection:indexPath.section]);
            UITableViewCell *cell = [UITableViewCell new];
            cell.backgroundColor = UIColor.clearColor;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            return cell;
        }
        default: {
            UITableViewCell *cell = %orig(tableView, origIndexPath(self, indexPath));
            // 复用到借过的 cell 时把藏掉的子视图放出来
            for (UIView *sub in objc_getAssociatedObject(cell, &kXHSBorrowedKey)) sub.hidden = NO;
            objc_setAssociatedObject(cell, &kXHSBorrowedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            return cell;
        }
    }
}

- (void)tableView:(UITableView *)tableView willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath {
    switch (saveRowKind(self, indexPath)) {
        case XHSSaveRowSave:
        case XHSSaveRowSpacer:
            return;
        default:
            %orig(tableView, cell, origIndexPath(self, indexPath));
    }
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    switch (saveRowKind(self, indexPath)) {
        case XHSSaveRowSave: return 52.0;
        case XHSSaveRowSpacer: return 12.0;
        default: return %orig(tableView, origIndexPath(self, indexPath));
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    switch (saveRowKind(self, indexPath)) {
        case XHSSaveRowSave: {
            NSDictionary *info = saveInfo(self);
            NSString *url = info[@"url"], *kind = info[@"kind"], *name = info[@"name"];
            [self dismissViewControllerAnimated:YES completion:^{ downloadAndShare(url, [kind isEqualToString:@"voice"], name); }];
            return;
        }
        case XHSSaveRowSpacer:
            return;
        default:
            %orig(tableView, origIndexPath(self, indexPath));
    }
}

%end

// 原生 cell 在 layoutSubviews 里按卡片里的位置给 contentView 套圆角遮罩（半径 12）。保存卡单独一张，四角都圆
%hook XYCommentFeecbackCell

- (void)layoutSubviews {
    %orig;
    UITableViewCell *cell = (UITableViewCell *)self;
    if (!objc_getAssociatedObject(cell, &kXHSBorrowedKey)) return;
    CAShapeLayer *mask = [CAShapeLayer layer];
    mask.path = [UIBezierPath bezierPathWithRoundedRect:cell.contentView.bounds byRoundingCorners:UIRectCornerAllCorners cornerRadii:CGSizeMake(12, 12)].CGPath;
    cell.contentView.layer.mask = mask;
}

%end

#pragma mark - 头像、封面保存

// 头像、封面的大图浏览器（XYPBPhotoBrowser）。自带的下载按钮是右下角一个小图标，很多时候服务器不让显示，
// 强制显示了点下去也不存。改成在 Like 那一列下面加一行原生样式的「保存」，存原图。
// 没有 Like 那一列时才显示小图标，点了也走这里
static char kXHSPhotoSaveKey;

static XYPBPhotoBrowser *photoBrowserFor(UIView *view) {
    for (UIResponder *responder = view; responder; responder = responder.nextResponder) {
        if ([responder isKindOfClass:objc_getClass("XYPBPhotoBrowser")]) return (XYPBPhotoBrowser *)responder;
    }
    return nil;
}

static NSString *photoBrowserURL(XYPBPhotoBrowser *browser) {
    NSArray *urls = [browser photoURLs];
    if (![urls isKindOfClass:NSArray.class] || !urls.count) return nil;
    NSInteger index = [browser currentImageIndex];
    id url = index >= 0 && index < (NSInteger)urls.count ? urls[index] : urls.firstObject;
    NSString *string = [url isKindOfClass:NSURL.class] ? [url absoluteString] : ([url isKindOfClass:NSString.class] ? url : nil);
    // 带 imageView2 参数的是 540 宽的 webp 缩略图，去掉参数就是原图
    NSRange range = [string rangeOfString:@"?imageView2"];
    return range.location == NSNotFound ? string : [string substringToIndex:range.location];
}

static void savePhotoBrowserImage(XYPBPhotoBrowser *browser) {
    NSString *url = photoBrowserURL(browser);
    // 头像是圆形裁切显示的，封面不是
    BOOL avatar = [browser respondsToSelector:@selector(imageCircleMask)] && [browser imageCircleMask];
    if (url) downloadAndShare(url, NO, avatar ? @"小红书头像" : @"小红书封面");
}

// 「保存」这行用自己的点按，不走表格选中：App 给动作列表包了一层统计代理，选中时先按行号取原生动作，这一行会越界崩掉
@interface XHSNativePhotoSaveTap : NSObject
@end

@implementation XHSNativePhotoSaveTap
- (void)tap:(UITapGestureRecognizer *)tap {
    UITableViewCell *cell = (UITableViewCell *)tap.view;
    [cell setHighlighted:YES animated:NO];
    [cell setHighlighted:NO animated:YES];
    savePhotoBrowserImage(photoBrowserFor(cell));
}
@end

%hook XYPBPhotoBrowser

- (BOOL)shouldShowDownloadButton {
    if (!on(kXHSNativeAvatarDownload)) return %orig;
    NSArray *actions = [self respondsToSelector:@selector(userActionsArray)] ? [self userActionsArray] : nil;
    return [actions isKindOfClass:NSArray.class] && actions.count ? %orig : YES;
}

- (void)downloadButtonTapped:(id)sender {
    if (on(kXHSNativeAvatarDownload) && photoBrowserURL(self)) return savePhotoBrowserImage(self);
    %orig;
}

%end

%hook XYPBPhotoUserActions

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    NSInteger count = %orig;
    BOOL add = on(kXHSNativeAvatarDownload) && count > 0 && photoBrowserURL(photoBrowserFor(tableView));
    objc_setAssociatedObject(self, &kXHSPhotoSaveKey, add ? @(count) : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!add) return count;
    // 有了这一行，右下角的小下载图标就不要了
    [photoBrowserFor(tableView) downloadButton].hidden = YES;
    // 列表高度是按行数写死的约束（行数 × 行高），底边固定，加高一行让「保存」排在 Like 下面。
    // 行高在第一次改之前从约束里算出来记住（这里问行高会反过来再问行数，递归）
    dispatch_async(dispatch_get_main_queue(), ^{
        for (NSLayoutConstraint *constraint in tableView.constraints) {
            if (constraint.firstItem != tableView || constraint.firstAttribute != NSLayoutAttributeHeight || constraint.secondItem) continue;
            NSNumber *rowHeight = objc_getAssociatedObject(constraint, &kXHSPhotoSaveKey);
            if (!rowHeight) {
                rowHeight = @(constraint.constant / count);
                objc_setAssociatedObject(constraint, &kXHSPhotoSaveKey, rowHeight, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            CGFloat height = rowHeight.doubleValue * (count + 1);
            if (fabs(constraint.constant - height) > 0.5) constraint.constant = height;
        }
    });
    return count + 1;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSNumber *count = objc_getAssociatedObject(self, &kXHSPhotoSaveKey);
    if (!count || indexPath.row < count.integerValue) {
        UITableViewCell *cell = %orig;
        if (count && indexPath.row == count.integerValue - 1) {
            // Like 不再是最后一行，把它和「保存」之间的分隔线放出来
            if ([cell respondsToSelector:@selector(separatorView)]) ((XYPBActionCell *)cell).separatorView.hidden = NO;
        }
        return cell;
    }
    // 不借 Like 那行：它的心形动画按钮是共用的，借一次就被挪进这行。单独建一个同类的原生 cell，复用 ID 分开
    static NSString *const reuseID = @"XHSNativePhotoSave";
    XYPBActionCell *cell = [tableView dequeueReusableCellWithIdentifier:reuseID];
    if (!cell) {
        cell = [[objc_getClass("XYPBPhotoBrowser.ActionTableViewCell") alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:reuseID];
        static XHSNativePhotoSaveTap *handler;
        if (!handler) handler = [XHSNativePhotoSaveTap new];
        [cell addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:handler action:@selector(tap:)]];
    }
    if (![cell respondsToSelector:@selector(titleLabel)]) return cell;
    cell.titleLabel.text = @"保存";
    UIImageSymbolConfiguration *config = [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightRegular];
    cell.iconImageView.image = [[UIImage systemImageNamed:@"arrow.down.to.line" withConfiguration:config] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    cell.iconImageView.contentMode = UIViewContentModeCenter;
    cell.iconImageView.tintColor = cell.titleLabel.textColor;
    cell.separatorView.hidden = YES;                             // 最后一行不要分隔线
    return cell;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSNumber *count = objc_getAssociatedObject(self, &kXHSPhotoSaveKey);
    if (count && indexPath.row >= count.integerValue) return %orig(tableView, [NSIndexPath indexPathForRow:0 inSection:indexPath.section]);
    return %orig;
}

// 曝光统计按行号去取原生的动作数组，「保存」这一行会越界崩掉，按第 0 行算
- (id)impressionUUIDForIndexPath:(NSIndexPath *)indexPath inScene:(id)scene {
    NSNumber *count = objc_getAssociatedObject(self, &kXHSPhotoSaveKey);
    if (count && indexPath.row >= count.integerValue) return %orig([NSIndexPath indexPathForRow:0 inSection:indexPath.section], scene);
    return %orig;
}

%end

%ctor {
    %init(XYPBPhotoBrowser = objc_getClass("XYPBPhotoBrowser"),
          XYVFGestureView = objc_getClass("XYOldNoteModule.VFGestureView"),
          XYVideoFeedPlayerView = objc_getClass("XYOldNoteModule.VideoFeedPlayerView"),
          XYNoteContentView = objc_getClass("XYNoteModule.NoteContentView"),
          XYVTBottomBarView = objc_getClass("XYOldNoteModule.VTBottomBarView"),
          XYSearchImagePreviewCell = objc_getClass("XYSearchKit.SearchImagePreviewCell"),
          XYVTNoteContentFooterView = objc_getClass("XYOldNoteModule.VTNoteContentFooterView"),
          XYCFPRouter = objc_getClass("XYNoteBasic.CommentFeedbackPanelRouter"),
          XYCommentFeecbackCell = objc_getClass("XYNoteBasic.CommentFeecbackCell"),
          XYPBPhotoUserActions = objc_getClass("XYPBPhotoBrowser.XYPBPhotoUserActions"));
}
