// 2019년 v1 앱의 모델을 그대로 옮겨, 당시의 실제 Realm 4.3.0으로 테스트용 DB 파일을 만든다. (앱에는 포함되지 않는다)
//   -DV0 를 주면 v1.0.0(스키마 0), 없으면 v1.0.1(스키마 1) 파일이 만들어진다.
#import <Realm/Realm.h>
#ifdef V0
// v1.0.0: gOrder 없음, 할 일은 DataTask
@interface DataTask : RLMObject
@property NSInteger taskNo; @property NSInteger groupNo; @property NSString *title; @property BOOL isCheck; @property BOOL isDateNoti;
@property NSDate *date; @property NSInteger week; @property NSInteger day; @property NSString *pRepeatType; @property BOOL isLocNoti;
@property NSString *locTitle; @property NSString *plocType; @property double longitude; @property double latitude; @property double radius;
@end
RLM_ARRAY_TYPE(DataTask)
@interface DataGroup : RLMObject
@property NSInteger groupNo; @property NSString *title; @property RLMArray<DataTask *><DataTask> *listTask; @property NSInteger colorIndex;
@end
@implementation DataTask
#else
@interface DataTaskv2 : RLMObject
@property NSInteger taskNo; @property NSString *title; @property BOOL isCheck; @property BOOL isDateNoti;
@property NSDate *date; @property NSInteger week; @property NSInteger day; @property NSInteger tOrder; @property NSString *pRepeatType; @property BOOL isLocNoti;
@property NSString *locTitle; @property NSString *plocType; @property double longitude; @property double latitude; @property double radius;
@end
RLM_ARRAY_TYPE(DataTaskv2)
@interface DataGroup : RLMObject
@property NSInteger groupNo; @property NSInteger gOrder; @property NSString *title; @property RLMArray<DataTaskv2 *><DataTaskv2> *listTask; @property NSInteger colorIndex;
@end
@implementation DataTaskv2
#endif
+ (NSString *)primaryKey { return @"taskNo"; }
+ (NSArray *)requiredProperties { return @[@"title", @"date", @"pRepeatType", @"locTitle", @"plocType"]; }
@end
@implementation DataGroup
+ (NSString *)primaryKey { return @"groupNo"; }
+ (NSArray *)requiredProperties { return @[@"title"]; }
@end
int main(int c, char **v) { @autoreleasepool {
  NSString *path = @(v[1]); [NSFileManager.defaultManager removeItemAtPath:path error:nil];
  RLMRealmConfiguration *cfg = [RLMRealmConfiguration new]; cfg.fileURL = [NSURL fileURLWithPath:path];
  NSCalendar *cal = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
  NSDateComponents *t = [NSDateComponents new]; t.hour = 9; t.minute = 30; NSDate *timeOnly = [cal dateFromComponents:t]; // v1 반복 알림은 연도가 없다
  t.year = 2020; t.month = 3; t.day = 15; NSDate *fixed = [cal dateFromComponents:t];
  // taskNo, group, title, done, dateNoti, repeat, week, day, locNoti, locType
  NSArray *rows = @[
    @[@1,@0,@"매일 물 마시기",@NO,@YES,@"매일",@1,@1,@NO,@"도착할 때"], @[@2,@0,@"매주 분리수거",@NO,@YES,@"매주",@4,@1,@NO,@"도착할 때"],
    @[@3,@0,@"매월 월세",@NO,@YES,@"매월",@1,@25,@NO,@"도착할 때"], @[@4,@0,@"한 번 병원",@NO,@YES,@"반복안함",@1,@1,@NO,@"도착할 때"],
    @[@5,@2,@"도착하면 우유",@NO,@NO,@"반복안함",@1,@1,@YES,@"도착할 때"], @[@6,@2,@"출발하면 전화",@NO,@NO,@"반복안함",@1,@1,@YES,@"출발할 때"],
    @[@7,@2,@"완료한 매일",@YES,@YES,@"매일",@1,@1,@NO,@"도착할 때"], @[@9,@5,@"알림 없음 🎉",@NO,@NO,@"반복안함",@1,@1,@NO,@"도착할 때"] ];
  NSArray *groups = @[ @[@0,@"기본그룹",@0], @[@2,@"집 💫",@3], @[@5,@"회사",@9], @[@6,@"빈 그룹",@1] ];
#ifdef V0
  cfg.schemaVersion = 0; cfg.objectClasses = @[DataGroup.class, DataTask.class];
#else
  cfg.schemaVersion = 1; cfg.objectClasses = @[DataGroup.class, DataTaskv2.class];
#endif
  NSError *e; RLMRealm *r = [RLMRealm realmWithConfiguration:cfg error:&e]; if (!r) { NSLog(@"%@", e); return 1; }
  [r beginWriteTransaction]; int order = 3;
  for (NSArray *g in groups) { DataGroup *o = [DataGroup new]; o.groupNo = [g[0] integerValue]; o.title = g[1]; o.colorIndex = [g[2] integerValue];
#ifndef V0
    o.gOrder = order--; // 화면 순서가 번호 순서와 다른 경우
#endif
    [r addObject:o];
    for (NSArray *x in rows) if ([x[1] isEqual:g[0]]) {
#ifdef V0
      DataTask *k = [DataTask new]; k.groupNo = o.groupNo;
#else
      DataTaskv2 *k = [DataTaskv2 new]; k.tOrder = 100 - [x[0] integerValue];
#endif
      k.taskNo = [x[0] integerValue]; k.title = x[2]; k.isCheck = [x[3] boolValue]; k.isDateNoti = [x[4] boolValue]; k.pRepeatType = x[5];
      k.week = [x[6] integerValue]; k.day = [x[7] integerValue]; k.isLocNoti = [x[8] boolValue]; k.plocType = x[9];
      k.date = [x[5] isEqual:@"반복안함"] ? fixed : timeOnly; k.locTitle = k.isLocNoti ? @"서울역" : @""; k.latitude = k.isLocNoti ? 37.5547 : 0; k.longitude = k.isLocNoti ? 126.9707 : 0; k.radius = k.isLocNoti ? 250 : 100;
#ifdef V0
      [r addObject:k];
#else
      [o.listTask addObject:k];
#endif
    } }
  // 그룹이 이미 삭제되어 화면에 보이지 않던 할 일. 옮기지 않아야 한다.
#ifdef V0
  DataTask *lost = [DataTask new]; lost.groupNo = 3;
#else
  DataTaskv2 *lost = [DataTaskv2 new];
#endif
  lost.taskNo = 8; lost.title = @"삭제된 그룹의 할 일"; lost.date = fixed; lost.pRepeatType = @"반복안함"; lost.locTitle = @""; lost.plocType = @"도착할 때"; lost.radius = 100; lost.week = 1; lost.day = 1;
  [r addObject:lost];
  [r commitWriteTransaction]; NSLog(@"groups %lu", (unsigned long)[DataGroup allObjectsInRealm:r].count);
} return 0; }
