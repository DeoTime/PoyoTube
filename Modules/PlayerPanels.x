// Panels that open by themselves beside a video.
#import <UIKit/UIKit.h>
#import <YouTubeHeader/YTICommand.h>
#import "POYOSettings.h"

extern id POYOPlayerPart(id owner, NSString *name);

@interface YTICommand (POYOPlayer)
- (BOOL)isShowEngagementPanelCommand;
+ (id)yt_commandWithCommandExecutorCommand:(id)list;
@end

// The server sends the panels of a video together with one command to run once the page is ready. Leaving that command out keeps every
// panel available and only stops the page from opening one. [21.51.1]
static BOOL opensPanel(id command) {
    if (!POYOBool(@"player_no_auto_panels") || ![command isKindOfClass:%c(YTICommand)]) return NO;
    if ([command respondsToSelector:@selector(isShowEngagementPanelCommand)]) return [(YTICommand *)command isShowEngagementPanelCommand];
    return POYOPlayerPart(command, @"yt_showEngagementPanelEndpoint") != nil;
}
// Several commands may travel as one list. Then only the ones that open a panel are left out. nil means that nothing is left to run.
static id withoutPanels(id command) {
    if (!POYOBool(@"player_no_auto_panels") || ![command isKindOfClass:%c(YTICommand)]) return command;
    if (opensPanel(command)) return nil;
    YTICommandExecutorCommand *list = POYOPlayerPart(command, @"yt_commandExecutorCommand");
    if (![list respondsToSelector:@selector(commandsArray)] || ![list respondsToSelector:@selector(setCommandsArray:)]) return command;
    NSMutableArray *kept = [NSMutableArray new];
    for (id step in list.commandsArray) if (!opensPanel(step)) [kept addObject:step];
    if (kept.count == list.commandsArray.count) return command;
    if (!kept.count) return nil;
    if (![%c(YTICommand) respondsToSelector:@selector(yt_commandWithCommandExecutorCommand:)]) return command;
    YTICommandExecutorCommand *rest = [list copy]; // the server's own message stays as it is
    rest.commandsArray = kept;
    return [%c(YTICommand) yt_commandWithCommandExecutorCommand:rest];
}
%hook YTWatchController
- (void)loadEngagementPanels:(id)panels onUIReadyCommand:(id)command { %orig(panels, withoutPanels(command)); }
%end
%hook YTWatchNextResponseViewController
- (void)handleOnUiReadyCommand:(id)command watchNextResponse:(id)response {
    id rest = withoutPanels(command);
    if (rest || !command) %orig(rest, response);
}
%end

%ctor {
    @autoreleasepool {
        POYOAddBool(@"player_no_auto_panels", NO, POYOPagePlayer, @"Overlay content", @"Do not open panels by themselves", @"Such as live chat or the chapter list when a video starts. You can still open them.");
        %init;
    }
}
