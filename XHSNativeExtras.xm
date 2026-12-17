//
//  XHSNative
//
//  精简：去广告、直播卡片、弹幕按钮、红点、视频铺满。不依赖液态玻璃，各系统都加载，开关都默认关
//
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "XHSNativeConfig.h"
#import "XHSNativeHeaders.h"

@interface XYIndepHomeFeedDataSource : NSObject
@end

@interface AppDelegate : UIResponder
@end

@interface XYVFDanmakuSwitchButton : UIButton
@end

@interface XYVFDanmuSwitchButton : UIButton
@end

@interface XYVTBottomBarView : UIView
@end

@interface XYVFGestureView : UIView
@end

@interface XYVideoFeedPlayerView : UIView
- (CALayer *)bottomShadowLayer;
@end

static BOOL on(NSString *key) {
    return [XHSNativeConfig.shared isOn:key];
}

static NSString *text(id object, NSString *key) {
    id value = nil;
    @try { value = [object valueForKey:key]; } @catch (NSException *exception) {}
    return [value isKindOfClass:NSString.class] && [value length] ? value : nil;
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

%ctor {
    %init(XYVFGestureView = objc_getClass("XYOldNoteModule.VFGestureView"),
          XYVideoFeedPlayerView = objc_getClass("XYOldNoteModule.VideoFeedPlayerView"),
          XYVTBottomBarView = objc_getClass("XYOldNoteModule.VTBottomBarView"));
}
