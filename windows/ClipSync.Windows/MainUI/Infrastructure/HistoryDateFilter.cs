namespace ClipSync.Windows.MainUI.Infrastructure;

/// <summary>Date filter for the clipboard history list. Mac and Android use the same rules:
/// presets count whole local calendar days including today, and a custom range includes both end days.</summary>
public static class HistoryDateFilter
{
 public const string Any="Any time",Today="Today",Yesterday="Yesterday",Last7Days="Last 7 days",Last30Days="Last 30 days",Custom="Custom range";
 public static readonly IReadOnlyList<string> Options=[Any,Today,Yesterday,Last7Days,Last30Days,Custom];

 /// <summary>Half-open [start, end) range in local time, or null when every date matches.</summary>
 public static (DateTime Start,DateTime End)? Range(string filter,DateTime now,DateTime? from=null,DateTime? to=null)
 {
  var today=now.Date;
  switch(filter)
  {
   case Today:return (today,today.AddDays(1));
   case Yesterday:return (today.AddDays(-1),today);
   case Last7Days:return (today.AddDays(-6),today.AddDays(1));
   case Last30Days:return (today.AddDays(-29),today.AddDays(1));
   case Custom:
    if(from is null&&to is null)return null;
    var first=from?.Date??DateTime.MinValue;var last=to?.Date??DateTime.MaxValue.Date.AddDays(-1);
    if(first>last)(first,last)=(last,first);
    return (first,last.AddDays(1));
   default:return null;
  }
 }

 public static bool Contains(string filter,DateTimeOffset at,DateTime now,DateTime? from=null,DateTime? to=null)
 {
  if(Range(filter,now,from,to) is not{} range)return true;
  var local=at.LocalDateTime;
  return local>=range.Start&&local<range.End;
 }
}
