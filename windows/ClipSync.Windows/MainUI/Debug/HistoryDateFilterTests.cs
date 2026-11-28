#if DEBUG
using ClipSync.Windows.MainUI.Infrastructure;
namespace ClipSync.Windows.MainUI.Debug;
public static class HistoryDateFilterTests
{
 public static void Run()
 {
  var now=new DateTime(2026,11,28,9,30,0,DateTimeKind.Local);
  DateTimeOffset At(int m,int d,int h=12,int min=0)=>new(new DateTime(2026,m,d,h,min,0,DateTimeKind.Local));
  void Check(bool expected,string filter,DateTimeOffset at,DateTime? from=null,DateTime? to=null){if(HistoryDateFilter.Contains(filter,at,now,from,to)!=expected)throw new Exception($"History date filter: {filter} {at:yyyy-MM-dd HH:mm} expected {expected}");}
  Check(true,HistoryDateFilter.Today,At(11,28,0,0));Check(true,HistoryDateFilter.Today,At(11,28,23,59));Check(false,HistoryDateFilter.Today,At(11,27,23,59));
  Check(true,HistoryDateFilter.Yesterday,At(11,27,0,0));Check(false,HistoryDateFilter.Yesterday,At(11,28,0,0));Check(false,HistoryDateFilter.Yesterday,At(11,26,23,59));
  Check(true,HistoryDateFilter.Last7Days,At(11,22,0,0));Check(false,HistoryDateFilter.Last7Days,At(11,21,23,59));
  Check(true,HistoryDateFilter.Last30Days,At(10,30,0,0));Check(false,HistoryDateFilter.Last30Days,At(10,29,23,59));
  Check(true,HistoryDateFilter.Any,new DateTimeOffset(2001,1,1,0,0,0,TimeSpan.Zero));
  DateTime from=new(2026,11,1,18,0,0),to=new(2026,11,3,6,0,0);
  Check(true,HistoryDateFilter.Custom,At(11,1,0,0),from,to);Check(true,HistoryDateFilter.Custom,At(11,3,23,59),from,to);
  Check(false,HistoryDateFilter.Custom,At(10,31,23,59),from,to);Check(false,HistoryDateFilter.Custom,At(11,4,0,0),from,to);
  Check(true,HistoryDateFilter.Custom,At(11,2),to,from);Check(true,HistoryDateFilter.Custom,At(11,20),from,null);Check(true,HistoryDateFilter.Custom,At(1,1));
 }
}
#endif
