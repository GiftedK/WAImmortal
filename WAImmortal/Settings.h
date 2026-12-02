#import <UIKit/UIKit.h>

@interface WAImmortalSettings : NSObject

@property (nonatomic, assign) BOOL antiViewOnce;
@property (nonatomic, assign) BOOL anonymousStatus;
@property (nonatomic, assign) BOOL manualBlueTicks;
@property (nonatomic, assign) BOOL disableTyping;
@property (nonatomic, assign) BOOL antiRevoke;
@property (nonatomic, assign) BOOL hideMetaAIButton;
@property (nonatomic, assign) BOOL hideChannelsTab;
@property (nonatomic, assign) BOOL hideCommunitiesTab;
@property (nonatomic, assign) BOOL sendHaptics;
@property (nonatomic, assign) BOOL statusDownloader;
@property (nonatomic, assign) BOOL callConfirm;
@property (nonatomic, assign) BOOL unlimitedPinnedChats;
@property (nonatomic, assign) BOOL bypassForwardLimit;
@property (nonatomic, assign) BOOL voiceNoteExporter;
@property (nonatomic, assign) BOOL lockAllChats;
@property (nonatomic, assign) NSInteger archivedChatsPosition; // 0=Top (Default), 1=Bottom, 2=Hidden
@property (nonatomic, assign) BOOL freezeLastSeen;
@property (nonatomic, assign) BOOL stealthVoiceNotes;
@property (nonatomic, assign) BOOL hideOSUpdateBanner;
@property (nonatomic, assign) NSInteger spoofProfile; // 0=Auto (Device-Matched), 1=Safe (Same-Major)
@property (nonatomic, assign) BOOL shakeToOpen;

+ (instancetype)sharedSettings;
- (void)loadSettings;
- (void)saveSettings;

@end

extern NSString *waimmortal_activeNetworkOSVersion(void);
extern NSString *waimmortal_activeNetworkOSBuild(void);
extern NSString *waimmortal_activeRuntimeOSVersion(void);
extern NSString *waimmortal_deviceMachineIdentifier(void);

@interface WAImmortalSettingsViewController : UITableViewController
@end
