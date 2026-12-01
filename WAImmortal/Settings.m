#import "Settings.h"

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
    NSDictionary *plist = [NSDictionary dictionaryWithContentsOfFile:PREFS_PATH];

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

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellID = @"WAImmortalCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cellID];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;

    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
    UISwitch *toggle = [[UISwitch alloc] init];
    [toggle addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];

    if (indexPath.section == 0) {
        // Privacy & Stealth
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = @"Anti-View-Once";
                cell.detailTextLabel.text = @"View disappearing photos/videos indefinitely";
                toggle.on = s.antiViewOnce;
                toggle.tag = 100;
                cell.accessoryView = toggle;
                break;
            case 1:
                cell.textLabel.text = @"Ghost Status Viewing";
                cell.detailTextLabel.text = @"View status updates without sending view receipts";
                toggle.on = s.anonymousStatus;
                toggle.tag = 101;
                cell.accessoryView = toggle;
                break;
            case 2:
                cell.textLabel.text = @"Manual Blue Ticks";
                cell.detailTextLabel.text = @"Send read receipts only when you reply";
                toggle.on = s.manualBlueTicks;
                toggle.tag = 102;
                cell.accessoryView = toggle;
                break;
            case 3:
                cell.textLabel.text = @"Disable Typing Indicator";
                cell.detailTextLabel.text = @"Hide 'typing...' and 'recording audio...'";
                toggle.on = s.disableTyping;
                toggle.tag = 103;
                cell.accessoryView = toggle;
                break;
            case 4:
                cell.textLabel.text = @"Message Anti-Revoke";
                cell.detailTextLabel.text = @"Keep messages deleted by sender (marked with 🗑️)";
                toggle.on = s.antiRevoke;
                toggle.tag = 104;
                cell.accessoryView = toggle;
                break;
            case 5:
                cell.textLabel.text = @"Ghost Presence / Freeze Last Seen";
                cell.detailTextLabel.text = @"Stay completely offline to others while actively chatting";
                toggle.on = s.freezeLastSeen;
                toggle.tag = 105;
                cell.accessoryView = toggle;
                break;
            case 6:
                cell.textLabel.text = @"Voice Note Stealth (No Blue Mic)";
                cell.detailTextLabel.text = @"Listen to voice notes without turning microphone blue";
                toggle.on = s.stealthVoiceNotes;
                toggle.tag = 106;
                cell.accessoryView = toggle;
                break;
        }
    } else if (indexPath.section == 1) {
        // Calls & Chat Super-Powers
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = @"Call Confirm / Call Guard";
                cell.detailTextLabel.text = @"Confirmation prompt before starting voice or video calls";
                toggle.on = s.callConfirm;
                toggle.tag = 400;
                cell.accessoryView = toggle;
                break;
            case 1:
                cell.textLabel.text = @"Unlimited Pinned Chats";
                cell.detailTextLabel.text = @"Bypass WhatsApp's 3-chat pin limit";
                toggle.on = s.unlimitedPinnedChats;
                toggle.tag = 401;
                cell.accessoryView = toggle;
                break;
            case 2:
                cell.textLabel.text = @"Bypass Forward Limit";
                cell.detailTextLabel.text = @"Forward messages to more than 5 chats simultaneously";
                toggle.on = s.bypassForwardLimit;
                toggle.tag = 402;
                cell.accessoryView = toggle;
                break;
            case 3:
                cell.textLabel.text = @"Lock All Chats (Face ID)";
                cell.detailTextLabel.text = @"Require Face ID when opening any conversation";
                toggle.on = s.lockAllChats;
                toggle.tag = 404;
                cell.accessoryView = toggle;
                break;
        }
    } else if (indexPath.section == 2) {
        // Interface & Declutter
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = @"Hide Meta AI Floating Button";
                cell.detailTextLabel.text = @"Removes bottom-right floating AI button in chats list";
                toggle.on = s.hideMetaAIButton;
                toggle.tag = 200;
                cell.accessoryView = toggle;
                break;
            case 1:
                cell.textLabel.text = @"Hide Channels Tab";
                cell.detailTextLabel.text = @"Removes Updates/Channels tab from bottom bar";
                toggle.on = s.hideChannelsTab;
                toggle.tag = 201;
                cell.accessoryView = toggle;
                break;
            case 2:
                cell.textLabel.text = @"Hide Communities Tab";
                cell.detailTextLabel.text = @"Removes Communities tab from bottom bar";
                toggle.on = s.hideCommunitiesTab;
                toggle.tag = 202;
                cell.accessoryView = toggle;
                break;
            case 3: {
                cell.textLabel.text = @"Archived Chats Position";
                cell.detailTextLabel.text = @"Placement of the Archived folder";
                UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:@[@"Top", @"Bottom", @"Hidden"]];
                seg.selectedSegmentIndex = s.archivedChatsPosition;
                [seg addTarget:self action:@selector(archivedPositionChanged:) forControlEvents:UIControlEventValueChanged];
                cell.accessoryView = seg;
                break;
            }
            case 4:
                cell.textLabel.text = @"Haptic Feedback on Send";
                cell.detailTextLabel.text = @"Tactile vibration when dispatching messages";
                toggle.on = s.sendHaptics;
                toggle.tag = 203;
                cell.accessoryView = toggle;
                break;
        }
    } else if (indexPath.section == 3) {
        // Media & Audio
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = @"Voice Note Exporter";
                cell.detailTextLabel.text = @"Save voice notes directly to Files or other apps";
                toggle.on = s.voiceNoteExporter;
                toggle.tag = 300;
                cell.accessoryView = toggle;
                break;
            case 1:
                cell.textLabel.text = @"Status Downloader";
                cell.detailTextLabel.text = @"Save photos and videos directly to Camera Roll";
                toggle.on = s.statusDownloader;
                toggle.tag = 301;
                cell.accessoryView = toggle;
                break;
        }
    } else if (indexPath.section == 4) {
        // Firmware Spoofing
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = @"Spoofed System Version";
                cell.detailTextLabel.text = [NSString stringWithFormat:@"Reported: iOS %@ (%@) | Runtime: %@ (%@)",
                    waimmortal_activeNetworkOSVersion(),
                    waimmortal_activeNetworkOSBuild(),
                    waimmortal_activeRuntimeOSVersion(),
                    waimmortal_deviceMachineIdentifier()];
                cell.accessoryType = UITableViewCellAccessoryCheckmark;
                break;
            case 1: {
                cell.textLabel.text = @"Spoof Profile";
                cell.detailTextLabel.text = @"Auto (device-matched) or Safe (same-major)";
                UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:@[@"Auto", @"Safe"]];
                seg.selectedSegmentIndex = (s.spoofProfile == 1) ? 1 : 0;
                [seg addTarget:self action:@selector(spoofProfileChanged:) forControlEvents:UIControlEventValueChanged];
                cell.accessoryView = seg;
                break;
            }
            case 2:
                cell.textLabel.text = @"Hide OS Update Banner";
                cell.detailTextLabel.text = @"Suppresses iOS update warning banners & alerts";
                toggle.on = s.hideOSUpdateBanner;
                toggle.tag = 500;
                cell.accessoryView = toggle;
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
