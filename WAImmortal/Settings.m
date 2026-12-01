#import "Settings.h"
#include <unistd.h>

#define PREFS_PATH @"/var/jb/var/mobile/Library/Preferences/com.turkbro.waimmortal.plist"

@implementation WAImmortalSettings

+ (instancetype)sharedSettings {
    static WAImmortalSettings *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[WAImmortalSettings alloc] init];
        [shared loadSettings];
    });
    return shared;
}

- (void)loadSettings {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSDictionary *plist = (access("/var/jb", F_OK) == 0) ? [NSDictionary dictionaryWithContentsOfFile:PREFS_PATH] : nil;

    // Read with smart defaults (mostly enabled for privacy/anti-expiry features)
    self.antiViewOnce = [self boolForKey:@"antiViewOnce" defaults:defaults plist:plist defaultVal:YES];
    self.anonymousStatus = [self boolForKey:@"anonymousStatus" defaults:defaults plist:plist defaultVal:YES];
    self.manualBlueTicks = [self boolForKey:@"manualBlueTicks" defaults:defaults plist:plist defaultVal:NO];
    self.disableTyping = [self boolForKey:@"disableTyping" defaults:defaults plist:plist defaultVal:YES];
    self.antiRevoke = [self boolForKey:@"antiRevoke" defaults:defaults plist:plist defaultVal:YES];
    self.hideMetaAIButton = [self boolForKey:@"hideMetaAIButton" defaults:defaults plist:plist defaultVal:YES];
    self.hideChannelsTab = [self boolForKey:@"hideChannelsTab" defaults:defaults plist:plist defaultVal:NO];
    self.hideCommunitiesTab = [self boolForKey:@"hideCommunitiesTab" defaults:defaults plist:plist defaultVal:NO];
    self.sendHaptics = [self boolForKey:@"sendHaptics" defaults:defaults plist:plist defaultVal:YES];
    self.statusDownloader = [self boolForKey:@"statusDownloader" defaults:defaults plist:plist defaultVal:YES];
    self.callConfirm = [self boolForKey:@"callConfirm" defaults:defaults plist:plist defaultVal:YES];
    self.unlimitedPinnedChats = [self boolForKey:@"unlimitedPinnedChats" defaults:defaults plist:plist defaultVal:YES];
    self.bypassForwardLimit = [self boolForKey:@"bypassForwardLimit" defaults:defaults plist:plist defaultVal:YES];
    self.voiceNoteExporter = [self boolForKey:@"voiceNoteExporter" defaults:defaults plist:plist defaultVal:YES];
    self.lockAllChats = [self boolForKey:@"lockAllChats" defaults:defaults plist:plist defaultVal:NO];
    self.archivedChatsPosition = [self integerForKey:@"archivedChatsPosition" defaults:defaults plist:plist defaultVal:0];
    self.freezeLastSeen = [self boolForKey:@"freezeLastSeen" defaults:defaults plist:plist defaultVal:NO];
    self.stealthVoiceNotes = [self boolForKey:@"stealthVoiceNotes" defaults:defaults plist:plist defaultVal:YES];
    self.hideOSUpdateBanner = [self boolForKey:@"hideOSUpdateBanner" defaults:defaults plist:plist defaultVal:YES];
    self.spoofProfile = [self integerForKey:@"spoofProfile" defaults:defaults plist:plist defaultVal:0];
}

- (NSInteger)integerForKey:(NSString *)key defaults:(NSUserDefaults *)defaults plist:(NSDictionary *)plist defaultVal:(NSInteger)defaultVal {
    if ([defaults objectForKey:key] != nil) {
        return [defaults integerForKey:key];
    }
    if (plist && plist[key] != nil) {
        return [plist[key] integerValue];
    }
    return defaultVal;
}

- (BOOL)boolForKey:(NSString *)key defaults:(NSUserDefaults *)defaults plist:(NSDictionary *)plist defaultVal:(BOOL)defaultVal {
    if ([defaults objectForKey:key] != nil) {
        return [defaults boolForKey:key];
    }
    if (plist && plist[key] != nil) {
        return [plist[key] boolValue];
    }
    return defaultVal;
}

- (void)saveSettings {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setBool:self.antiViewOnce forKey:@"antiViewOnce"];
    [defaults setBool:self.anonymousStatus forKey:@"anonymousStatus"];
    [defaults setBool:self.manualBlueTicks forKey:@"manualBlueTicks"];
    [defaults setBool:self.disableTyping forKey:@"disableTyping"];
    [defaults setBool:self.antiRevoke forKey:@"antiRevoke"];
    [defaults setBool:self.hideMetaAIButton forKey:@"hideMetaAIButton"];
    [defaults setBool:self.hideChannelsTab forKey:@"hideChannelsTab"];
    [defaults setBool:self.hideCommunitiesTab forKey:@"hideCommunitiesTab"];
    [defaults setBool:self.sendHaptics forKey:@"sendHaptics"];
    [defaults setBool:self.statusDownloader forKey:@"statusDownloader"];
    [defaults setBool:self.callConfirm forKey:@"callConfirm"];
    [defaults setBool:self.unlimitedPinnedChats forKey:@"unlimitedPinnedChats"];
    [defaults setBool:self.bypassForwardLimit forKey:@"bypassForwardLimit"];
    [defaults setBool:self.voiceNoteExporter forKey:@"voiceNoteExporter"];
    [defaults setBool:self.lockAllChats forKey:@"lockAllChats"];
    [defaults setInteger:self.archivedChatsPosition forKey:@"archivedChatsPosition"];
    [defaults setBool:self.freezeLastSeen forKey:@"freezeLastSeen"];
    [defaults setBool:self.stealthVoiceNotes forKey:@"stealthVoiceNotes"];
    [defaults setBool:self.hideOSUpdateBanner forKey:@"hideOSUpdateBanner"];
    [defaults setInteger:self.spoofProfile forKey:@"spoofProfile"];
    [defaults synchronize];

    if (access("/var/jb", F_OK) != 0) {
        return;
    }

    // Ensure preferences directory exists
    NSString *prefsDir = [PREFS_PATH stringByDeletingLastPathComponent];
    [[NSFileManager defaultManager] createDirectoryAtPath:prefsDir withIntermediateDirectories:YES attributes:nil error:nil];

    NSMutableDictionary *dict = [NSMutableDictionary dictionaryWithContentsOfFile:PREFS_PATH] ?: [NSMutableDictionary dictionary];
    dict[@"antiViewOnce"] = @(self.antiViewOnce);
    dict[@"anonymousStatus"] = @(self.anonymousStatus);
    dict[@"manualBlueTicks"] = @(self.manualBlueTicks);
    dict[@"disableTyping"] = @(self.disableTyping);
    dict[@"antiRevoke"] = @(self.antiRevoke);
    dict[@"hideMetaAIButton"] = @(self.hideMetaAIButton);
    dict[@"hideChannelsTab"] = @(self.hideChannelsTab);
    dict[@"hideCommunitiesTab"] = @(self.hideCommunitiesTab);
    dict[@"sendHaptics"] = @(self.sendHaptics);
    dict[@"statusDownloader"] = @(self.statusDownloader);
    dict[@"callConfirm"] = @(self.callConfirm);
    dict[@"unlimitedPinnedChats"] = @(self.unlimitedPinnedChats);
    dict[@"bypassForwardLimit"] = @(self.bypassForwardLimit);
    dict[@"voiceNoteExporter"] = @(self.voiceNoteExporter);
    dict[@"lockAllChats"] = @(self.lockAllChats);
    dict[@"archivedChatsPosition"] = @(self.archivedChatsPosition);
    dict[@"freezeLastSeen"] = @(self.freezeLastSeen);
    dict[@"stealthVoiceNotes"] = @(self.stealthVoiceNotes);
    dict[@"hideOSUpdateBanner"] = @(self.hideOSUpdateBanner);
    dict[@"spoofProfile"] = @(self.spoofProfile);

    [dict writeToFile:PREFS_PATH atomically:YES];
}

@end

// -------------------------------------------------------------
// In-App Settings Table View Controller
// -------------------------------------------------------------
@implementation WAImmortalSettingsViewController

- (instancetype)init {
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"WAImmortal";
    self.navigationController.navigationBar.prefersLargeTitles = YES;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 64.0;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(dismissSelf)];
}

- (void)dismissSelf {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 5;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"Privacy & Stealth";
        case 1: return @"Calls & Chat Super-Powers";
        case 2: return @"Interface & Declutter";
        case 3: return @"Media & Audio";
        case 4: return @"Firmware Spoofing";
        default: return @"";
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"Manual Blue Ticks only dispatches read receipts once you actually send a reply in that chat.";
        case 1: return @"Call Confirm prevents accidental calls. Unlimited Pins & Forward Bypass remove arbitrary client caps.";
        case 2: return @"Hiding the Meta AI button leaves the regular Meta AI chat entry in your chats list intact.";
        case 3: return @"Voice Note Exporter enables native Save / Share on voice memos to export them directly to Files.";
        case 4: return @"Auto matches your hardware to the latest Apple-patched iOS & build for WhatsApp's servers while keeping UIKit runtime checks safely on your real major iOS. Restart WhatsApp after changing Spoof Profile.";
        default: return @"";
    }
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case 0: return 7;
        case 1: return 4;
        case 2: return 5;
        case 3: return 2;
        case 4: return 3;
        default: return 0;
    }
}

- (UISwitch *)makeToggleWithTag:(NSInteger)tag isOn:(BOOL)isOn {
    UISwitch *toggle = [[UISwitch alloc] init];
    toggle.on = isOn;
    toggle.tag = tag;
    [toggle addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
    return toggle;
}

- (UISegmentedControl *)makeCompactSegmentedWithItems:(NSArray<NSString *> *)items selected:(NSInteger)selected action:(SEL)action {
    UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:items];
    [seg setTitleTextAttributes:@{NSFontAttributeName: [UIFont systemFontOfSize:12.0 weight:UIFontWeightMedium]} forState:UIControlStateNormal];
    [seg setTitleTextAttributes:@{NSFontAttributeName: [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold]} forState:UIControlStateSelected];
    seg.selectedSegmentIndex = (selected >= 0 && selected < (NSInteger)items.count) ? selected : 0;
    [seg sizeToFit];
    [seg addTarget:self action:action forControlEvents:UIControlEventValueChanged];
    return seg;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellID = @"WAImmortalCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cellID];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.numberOfLines = 0;
        cell.detailTextLabel.numberOfLines = 0;
        cell.detailTextLabel.lineBreakMode = NSLineBreakByWordWrapping;
        cell.detailTextLabel.textColor = [UIColor secondaryLabelColor];
    }
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;

    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];

    if (indexPath.section == 0) {
        // Privacy & Stealth
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = @"Anti-View-Once";
                cell.detailTextLabel.text = @"View disappearing photos/videos indefinitely";
                cell.accessoryView = [self makeToggleWithTag:100 isOn:s.antiViewOnce];
                break;
            case 1:
                cell.textLabel.text = @"Ghost Status Viewing";
                cell.detailTextLabel.text = @"View status updates without sending view receipts";
                cell.accessoryView = [self makeToggleWithTag:101 isOn:s.anonymousStatus];
                break;
            case 2:
                cell.textLabel.text = @"Manual Blue Ticks";
                cell.detailTextLabel.text = @"Send read receipts only when you reply";
                cell.accessoryView = [self makeToggleWithTag:102 isOn:s.manualBlueTicks];
                break;
            case 3:
                cell.textLabel.text = @"Disable Typing Indicator";
                cell.detailTextLabel.text = @"Hide 'typing...' and 'recording audio...'";
                cell.accessoryView = [self makeToggleWithTag:103 isOn:s.disableTyping];
                break;
            case 4:
                cell.textLabel.text = @"Message Anti-Revoke";
                cell.detailTextLabel.text = @"Keep messages deleted by sender (marked with 🗑️)";
                cell.accessoryView = [self makeToggleWithTag:104 isOn:s.antiRevoke];
                break;
            case 5:
                cell.textLabel.text = @"Ghost Presence / Freeze Last Seen";
                cell.detailTextLabel.text = @"Stay completely offline to others while actively chatting";
                cell.accessoryView = [self makeToggleWithTag:105 isOn:s.freezeLastSeen];
                break;
            case 6:
                cell.textLabel.text = @"Voice Note Stealth (No Blue Mic)";
                cell.detailTextLabel.text = @"Listen to voice notes without turning microphone blue";
                cell.accessoryView = [self makeToggleWithTag:106 isOn:s.stealthVoiceNotes];
                break;
        }
    } else if (indexPath.section == 1) {
        // Calls & Chat Super-Powers
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = @"Call Confirm / Call Guard";
                cell.detailTextLabel.text = @"Confirmation prompt before starting voice or video calls";
                cell.accessoryView = [self makeToggleWithTag:400 isOn:s.callConfirm];
                break;
            case 1:
                cell.textLabel.text = @"Unlimited Pinned Chats";
                cell.detailTextLabel.text = @"Bypass WhatsApp's 3-chat pin limit";
                cell.accessoryView = [self makeToggleWithTag:401 isOn:s.unlimitedPinnedChats];
                break;
            case 2:
                cell.textLabel.text = @"Bypass Forward Limit";
                cell.detailTextLabel.text = @"Forward messages to more than 5 chats simultaneously";
                cell.accessoryView = [self makeToggleWithTag:402 isOn:s.bypassForwardLimit];
                break;
            case 3:
                cell.textLabel.text = @"Lock All Chats (Face ID)";
                cell.detailTextLabel.text = @"Require Face ID when opening any conversation";
                cell.accessoryView = [self makeToggleWithTag:404 isOn:s.lockAllChats];
                break;
        }
    } else if (indexPath.section == 2) {
        // Interface & Declutter
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = @"Hide Meta AI Floating Button";
                cell.detailTextLabel.text = @"Removes bottom-right floating AI button in chats list";
                cell.accessoryView = [self makeToggleWithTag:200 isOn:s.hideMetaAIButton];
                break;
            case 1:
                cell.textLabel.text = @"Hide Channels Tab";
                cell.detailTextLabel.text = @"Removes Updates/Channels tab from bottom bar";
                cell.accessoryView = [self makeToggleWithTag:201 isOn:s.hideChannelsTab];
                break;
            case 2:
                cell.textLabel.text = @"Hide Communities Tab";
                cell.detailTextLabel.text = @"Removes Communities tab from bottom bar";
                cell.accessoryView = [self makeToggleWithTag:202 isOn:s.hideCommunitiesTab];
                break;
            case 3:
                cell.textLabel.text = @"Archived Chats Position";
                cell.detailTextLabel.text = @"Placement of the Archived folder";
                cell.accessoryView = [self makeCompactSegmentedWithItems:@[@"Top", @"Bottom", @"Hidden"]
                                                                selected:s.archivedChatsPosition
                                                                  action:@selector(archivedPositionChanged:)];
                break;
            case 4:
                cell.textLabel.text = @"Haptic Feedback on Send";
                cell.detailTextLabel.text = @"Tactile vibration when dispatching messages";
                cell.accessoryView = [self makeToggleWithTag:203 isOn:s.sendHaptics];
                break;
        }
    } else if (indexPath.section == 3) {
        // Media & Audio
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = @"Voice Note Exporter";
                cell.detailTextLabel.text = @"Save voice notes directly to Files or other apps";
                cell.accessoryView = [self makeToggleWithTag:300 isOn:s.voiceNoteExporter];
                break;
            case 1:
                cell.textLabel.text = @"Status Downloader";
                cell.detailTextLabel.text = @"Save photos and videos directly to Camera Roll";
                cell.accessoryView = [self makeToggleWithTag:301 isOn:s.statusDownloader];
                break;
        }
    } else if (indexPath.section == 4) {
        // Firmware Spoofing
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = @"Spoofed System Version";
                cell.detailTextLabel.text = [NSString stringWithFormat:@"Reported: iOS %@ (%@)\nRuntime: %@ (%@)",
                    waimmortal_activeNetworkOSVersion(),
                    waimmortal_activeNetworkOSBuild(),
                    waimmortal_activeRuntimeOSVersion(),
                    waimmortal_deviceMachineIdentifier()];
                cell.accessoryType = UITableViewCellAccessoryCheckmark;
                break;
            case 1:
                cell.textLabel.text = @"Spoof Profile";
                cell.detailTextLabel.text = @"Auto (device-matched) or Safe (same-major)";
                cell.accessoryView = [self makeCompactSegmentedWithItems:@[@"Auto", @"Safe"]
                                                                selected:(s.spoofProfile == 1) ? 1 : 0
                                                                  action:@selector(spoofProfileChanged:)];
                break;
            case 2:
                cell.textLabel.text = @"Hide OS Update Banner";
                cell.detailTextLabel.text = @"Suppresses iOS update warning banners & alerts";
                cell.accessoryView = [self makeToggleWithTag:500 isOn:s.hideOSUpdateBanner];
                break;
        }
    }

    return cell;
}

- (void)switchChanged:(UISwitch *)sender {
    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
    switch (sender.tag) {
        case 100: s.antiViewOnce = sender.isOn; break;
        case 101: s.anonymousStatus = sender.isOn; break;
        case 102: s.manualBlueTicks = sender.isOn; break;
        case 103: s.disableTyping = sender.isOn; break;
        case 104: s.antiRevoke = sender.isOn; break;
        case 105: s.freezeLastSeen = sender.isOn; break;
        case 106: s.stealthVoiceNotes = sender.isOn; break;
        case 200: s.hideMetaAIButton = sender.isOn; break;
        case 201: s.hideChannelsTab = sender.isOn; break;
        case 202: s.hideCommunitiesTab = sender.isOn; break;
        case 203: s.sendHaptics = sender.isOn; break;
        case 300: s.voiceNoteExporter = sender.isOn; break;
        case 301: s.statusDownloader = sender.isOn; break;
        case 400: s.callConfirm = sender.isOn; break;
        case 401: s.unlimitedPinnedChats = sender.isOn; break;
        case 402: s.bypassForwardLimit = sender.isOn; break;
        case 404: s.lockAllChats = sender.isOn; break;
        case 500: s.hideOSUpdateBanner = sender.isOn; break;
    }
    [s saveSettings];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification" object:nil];
}

- (void)spoofProfileChanged:(UISegmentedControl *)sender {
    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
    s.spoofProfile = sender.selectedSegmentIndex;
    [s saveSettings];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification" object:nil];
}

- (void)archivedPositionChanged:(UISegmentedControl *)sender {
    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
    s.archivedChatsPosition = sender.selectedSegmentIndex;
    [s saveSettings];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification" object:nil];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
}

@end
