// How the dislike service has been answering since the app started. Kept in memory only.
#import "DislikesAPI.h"

@interface POYODislikesStatistics : UITableViewController
@end
@implementation POYODislikesStatistics { NSArray<NSArray<NSString *> *> *_rows; }
- (instancetype)init {
    if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) self.title = @"Service statistics";
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.allowsSelection = NO;
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"value"];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refresh)];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh) name:POYODislikesArrived object:nil];
}
- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated]; [self refresh]; }

static NSString *number(int64_t n) { return [NSNumberFormatter localizedStringFromNumber:@(n) numberStyle:NSNumberFormatterDecimalStyle]; }
static NSString *milliseconds(double seconds) { return [number(llround(seconds * 1000)) stringByAppendingString:@" ms"]; }

- (void)refresh {
    poyo_net_stats s = [POYODislikes statistics];
    NSMutableArray *rows = [NSMutableArray arrayWithObject:@[@"Requests", number(s.requests)]];
    if (s.requests) {
        NSString *last = s.last_result == POYO_NET_LIMITED ? @"Asked for a pause" : s.last_result == POYO_NET_FAILED
            ? [@"No usable answer after " stringByAppendingString:milliseconds(s.last)] : milliseconds(s.last);
        [rows addObjectsFromArray:@[@[@"Without a usable answer", number(s.failed)], @[@"Told to pause", number(s.limited)], @[@"Latest response", last]]];
        if (poyo_net_good(&s))
            [rows addObjectsFromArray:@[@[@"Average response", milliseconds(poyo_net_average(&s))], @[@"Shortest response", milliseconds(s.shortest)],
                                        @[@"Longest response", milliseconds(s.longest)]]];
    }
    _rows = rows;
    [self.tableView reloadData];
}

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)section { return _rows.count; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)section {
    return @"Requests for counts since YouTube was started. Times are those of usable answers. The service is left alone for two minutes when it cannot be reached, and for ten when it asks for a pause.";
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [t dequeueReusableCellWithIdentifier:@"value" forIndexPath:ip];
    UIListContentConfiguration *c = UIListContentConfiguration.valueCellConfiguration;
    c.text = _rows[ip.row][0]; c.secondaryText = _rows[ip.row][1];
    cell.contentConfiguration = c;
    return cell;
}
@end

UIViewController *POYODislikesStatisticsController(void) { return [POYODislikesStatistics new]; }
