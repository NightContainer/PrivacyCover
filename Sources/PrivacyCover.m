@import ObjectiveC;
@import UIKit;

@interface LCUITweakHelper : NSObject
+ (void)registerSettingsPage:(UIViewController * (^)(void))builder;
@end

typedef NS_ENUM(NSInteger, CoverStyle) { CoverStyleGradient, CoverStyleColor, CoverStyleBlur };

static NSString *const StyleKey = @"Style";
static NSString *const TopColorKey = @"TopColor";
static NSString *const BottomColorKey = @"BottomColor";

static NSUserDefaults *defaults;

static CoverStyle SavedStyle(void) {
    return [defaults integerForKey:StyleKey];
}

static UIColor *SavedColor(NSString *key) {
    NSArray<NSNumber *> *rgb = [defaults arrayForKey:key];
    if (!rgb) return [UIColor colorWithWhite:key == TopColorKey ? 0.16 : 0.07 alpha:1];
    return [UIColor colorWithRed:rgb[0].doubleValue green:rgb[1].doubleValue blue:rgb[2].doubleValue alpha:1];
}

static void SaveColor(UIColor *color, NSString *key) {
    CGFloat r, g, b;
    [color getRed:&r green:&g blue:&b alpha:NULL];
    [defaults setObject:@[@(r), @(g), @(b)] forKey:key];
}

#pragma mark - Cover

@interface PrivacyCoverView : UIView
@end

@implementation PrivacyCoverView

+ (Class)layerClass { return CAGradientLayer.class; }

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    CoverStyle style = SavedStyle();
    if (style == CoverStyleBlur) {
        UIBlurEffect *effect = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterial];
        UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:effect];
        blur.frame = self.bounds;
        blur.autoresizingMask = self.autoresizingMask;
        [self addSubview:blur];
    } else {
        UIColor *top = SavedColor(TopColorKey);
        UIColor *bottom = style == CoverStyleGradient ? SavedColor(BottomColorKey) : top;
        ((CAGradientLayer *)self.layer).colors = @[(id)top.CGColor, (id)bottom.CGColor];
    }
    return self;
}

@end

static void RemoveCovers(UIWindowScene *scene) {
    for (UIWindow *window in scene.windows) {
        for (UIView *view in window.subviews) {
            if ([view isKindOfClass:PrivacyCoverView.class]) [view removeFromSuperview];
        }
    }
}

static void AddCovers(UIWindowScene *scene) {
    RemoveCovers(scene);
    for (UIWindow *window in scene.windows) {
        [window addSubview:[[PrivacyCoverView alloc] initWithFrame:window.bounds]];
    }
}

#pragma mark - Settings

@interface PrivacyCoverSettingsController : UITableViewController
@end

@implementation PrivacyCoverSettingsController

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return SavedStyle() == CoverStyleBlur ? 1 : 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 3;
    return SavedStyle() == CoverStyleGradient ? 2 : 1;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [UITableViewCell new];
    CoverStyle style = SavedStyle();
    if (indexPath.section == 0) {
        cell.textLabel.text = @[@"Gradient", @"Color", @"Blur"][indexPath.row];
        cell.accessoryType = indexPath.row == style ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
        return cell;
    }

    NSString *key = indexPath.row == 0 ? TopColorKey : BottomColorKey;
    cell.textLabel.text = style == CoverStyleColor ? @"Color" : @[@"Top", @"Bottom"][indexPath.row];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    UIColorWell *well = [UIColorWell new];
    well.title = cell.textLabel.text;
    well.supportsAlpha = NO;
    well.selectedColor = SavedColor(key);
    [well addAction:[UIAction actionWithHandler:^(UIAction *action) {
        SaveColor(((UIColorWell *)action.sender).selectedColor, key);
    }] forControlEvents:UIControlEventValueChanged];
    [well sizeToFit];
    cell.accessoryView = well;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section != 0) return;
    [defaults setInteger:indexPath.row forKey:StyleKey];
    [tableView reloadData];
}

@end

__attribute__((constructor))
static void PrivacyCoverInit(void) {
    defaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.nightcontainer.privacycover"];

    // iOS takes the app switcher's snapshot after this notification
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserverForName:UISceneWillDeactivateNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        if ([note.object isKindOfClass:UIWindowScene.class]) AddCovers(note.object);
    }];
    [center addObserverForName:UISceneDidActivateNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        if ([note.object isKindOfClass:UIWindowScene.class]) RemoveCovers(note.object);
    }];

    [objc_getClass("LCUITweakHelper") registerSettingsPage:^UIViewController *{
        return [[PrivacyCoverSettingsController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    }];
}
