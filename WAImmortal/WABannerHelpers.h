// Shared OS-update banner & Quick Promotion detection helpers for WAImmortal (Full & Lite).
#pragma once
#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>

static BOOL waimmortal_textIsOSUpdateWarning(NSString *text) {
    if (![text isKindOfClass:[NSString class]] || text.length == 0) return NO;
    if ([text localizedCaseInsensitiveContainsString:@"iOS update required"] ||
        [text localizedCaseInsensitiveContainsString:@"Update your software to protect your account"] ||
        [text localizedCaseInsensitiveContainsString:@"software to log back in"] ||
        [text localizedCaseInsensitiveContainsString:@"Update your phone's software"] ||
        [text localizedCaseInsensitiveContainsString:@"Update your phone to a newer version of iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"stop supporting this version of iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"Update to the latest version of iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"unsupported version of iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"WhatsApp will stop supporting"] ||
        [text localizedCaseInsensitiveContainsString:@"no longer supports older versions of iOS"] ||
        [text localizedCaseInsensitiveContainsString:@"no longer supports your phone"] ||
        [text localizedCaseInsensitiveContainsString:@"Settings > General > Software Update"]) {
        return YES;
    }
    BOOL mentionsOS = ([text localizedCaseInsensitiveContainsString:@"iOS"] ||
                       [text localizedCaseInsensitiveContainsString:@"operating system"] ||
                       [text localizedCaseInsensitiveContainsString:@"phone's software"] ||
                       [text localizedCaseInsensitiveContainsString:@"device's software"] ||
                       [text localizedCaseInsensitiveContainsString:@"your software"]);
    if (mentionsOS &&
        ([text localizedCaseInsensitiveContainsString:@"Software Update"] ||
         [text localizedCaseInsensitiveContainsString:@"protect your account"] ||
         [text localizedCaseInsensitiveContainsString:@"security update"] ||
         [text localizedCaseInsensitiveContainsString:@"continue using WhatsApp"] ||
         [text localizedCaseInsensitiveContainsString:@"newer version"] ||
         [text localizedCaseInsensitiveContainsString:@"latest version"] ||
         [text localizedCaseInsensitiveContainsString:@"outdated"])) {
        return YES;
    }
    return NO;
}

static BOOL waimmortal_urlIsOSUpdateTarget(NSString *urlStr) {
    if (![urlStr isKindOfClass:[NSString class]] || urlStr.length == 0) return NO;
    if ([urlStr localizedCaseInsensitiveContainsString:@"SOFTWARE_UPDATE"] ||
        [urlStr localizedCaseInsensitiveContainsString:@"about-supported-operating-systems"] ||
        [urlStr localizedCaseInsensitiveContainsString:@"supported-operating-systems"]) {
        return YES;
    }
    if ([urlStr localizedCaseInsensitiveContainsString:@"faq.whatsapp.com"] &&
        ([urlStr containsString:@"235550611220347"] ||
         [urlStr containsString:@"525561442958906"] ||
         [urlStr containsString:@"1464212650794302"])) {
        return YES;
    }
    return NO;
}

static NSString *waimmortal_safeStringProperty(id obj, SEL sel) {
    if (!obj || ![obj respondsToSelector:sel]) return nil;
    @try {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        id val = [obj performSelector:sel];
#pragma clang diagnostic pop
        if ([val isKindOfClass:[NSString class]]) return (NSString *)val;
        if ([val isKindOfClass:[NSAttributedString class]]) return [(NSAttributedString *)val string];
    } @catch (NSException *e) {}
    return nil;
}

static id waimmortal_safeObjectProperty(id obj, SEL sel) {
    if (!obj || ![obj respondsToSelector:sel]) return nil;
    @try {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        return [obj performSelector:sel];
#pragma clang diagnostic pop
    } @catch (NSException *e) {}
    return nil;
}

static BOOL waimmortal_isOSUpdateQuickPromotion(id promo) {
    if (!promo) return NO;
    id creative = waimmortal_safeObjectProperty(promo, NSSelectorFromString(@"qpCreative"));
    if (!creative) return NO;

    NSArray<NSString *> *textSels = @[@"title", @"content", @"header", @"footer"];
    for (NSString *selName in textSels) {
        NSString *s = waimmortal_safeStringProperty(creative, NSSelectorFromString(selName));
        if (waimmortal_textIsOSUpdateWarning(s)) return YES;
    }

    NSArray<NSString *> *actionSels = @[@"primaryAction", @"secondaryAction"];
    for (NSString *selName in actionSels) {
        id action = waimmortal_safeObjectProperty(creative, NSSelectorFromString(selName));
        if (!action) continue;
        if (waimmortal_textIsOSUpdateWarning(waimmortal_safeStringProperty(action, NSSelectorFromString(@"title")))) {
            return YES;
        }
        if (waimmortal_urlIsOSUpdateTarget(waimmortal_safeStringProperty(action, NSSelectorFromString(@"URL"))) ||
            waimmortal_urlIsOSUpdateTarget(waimmortal_safeStringProperty(action, NSSelectorFromString(@"fallbackURL")))) {
            return YES;
        }
    }

    id bullets = waimmortal_safeObjectProperty(creative, NSSelectorFromString(@"bulletListArray"));
    if ([bullets isKindOfClass:[NSArray class]]) {
        for (id bullet in (NSArray *)bullets) {
            if (waimmortal_textIsOSUpdateWarning(waimmortal_safeStringProperty(bullet, NSSelectorFromString(@"title"))) ||
                waimmortal_textIsOSUpdateWarning(waimmortal_safeStringProperty(bullet, NSSelectorFromString(@"subtitle")))) {
                return YES;
            }
        }
    }
    return NO;
}

static NSArray *waimmortal_filterOSUpdatePromotions(NSArray *promotions) {
    if (![promotions isKindOfClass:[NSArray class]] || promotions.count == 0) return promotions;
    NSMutableArray *filtered = nil;
    for (NSUInteger i = 0; i < promotions.count; i++) {
        id promo = promotions[i];
        if (waimmortal_isOSUpdateQuickPromotion(promo)) {
            if (!filtered) {
                filtered = [NSMutableArray arrayWithCapacity:promotions.count - 1];
                for (NSUInteger j = 0; j < i; j++) {
                    [filtered addObject:promotions[j]];
                }
            }
        } else if (filtered) {
            [filtered addObject:promo];
        }
    }
    return filtered ? [filtered copy] : promotions;
}

static BOOL waimmortal_bannerViewContainsOSUpdateWarning(UIView *v, int depth, BOOL allowTableCells) {
    if (!v || depth > 10) return NO;
    if ([v isKindOfClass:[UITabBar class]] || [v isKindOfClass:[UINavigationBar class]]) {
        return NO;
    }
    if (!allowTableCells && ([v isKindOfClass:[UITableView class]] || [v isKindOfClass:[UITableViewCell class]])) {
        return NO;
    }

    if ([v isKindOfClass:[UILabel class]]) {
        UILabel *lbl = (UILabel *)v;
        if (waimmortal_textIsOSUpdateWarning(lbl.text) ||
            waimmortal_textIsOSUpdateWarning(lbl.attributedText.string)) {
            return YES;
        }
    } else if ([v isKindOfClass:[UITextView class]]) {
        UITextView *tv = (UITextView *)v;
        if (waimmortal_textIsOSUpdateWarning(tv.text) ||
            waimmortal_textIsOSUpdateWarning(tv.attributedText.string)) {
            return YES;
        }
    } else if ([v isKindOfClass:[UIButton class]]) {
        UIButton *btn = (UIButton *)v;
        if (waimmortal_textIsOSUpdateWarning(btn.currentTitle) ||
            waimmortal_textIsOSUpdateWarning(btn.currentAttributedTitle.string)) {
            return YES;
        }
    } else {
        // Handles custom WhatsApp text views such as WDSAttributedLabel (UIView subclass with -text)
        // and WDSInsetBanner (with -config returning WDSBannerConfiguration having -title and -body).
        if (waimmortal_textIsOSUpdateWarning(waimmortal_safeStringProperty(v, @selector(text))) ||
            waimmortal_textIsOSUpdateWarning(waimmortal_safeStringProperty(v, @selector(attributedText)))) {
            return YES;
        }
        id cfg = waimmortal_safeObjectProperty(v, NSSelectorFromString(@"config"));
        if (cfg) {
            if (waimmortal_textIsOSUpdateWarning(waimmortal_safeStringProperty(cfg, NSSelectorFromString(@"title"))) ||
                waimmortal_textIsOSUpdateWarning(waimmortal_safeStringProperty(cfg, NSSelectorFromString(@"body")))) {
                return YES;
            }
        }
    }

    if (waimmortal_textIsOSUpdateWarning(v.accessibilityLabel) ||
        waimmortal_textIsOSUpdateWarning(v.accessibilityValue)) {
        return YES;
    }

    for (UIView *sub in v.subviews) {
        if (waimmortal_bannerViewContainsOSUpdateWarning(sub, depth + 1, allowTableCells)) {
            return YES;
        }
    }
    return NO;
}
