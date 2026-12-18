/// Refreshes the local log, attempting one eligible delivery first when online.
protocol TodayVisitRepository {
    func refreshToday(online: Bool) throws -> [Visit]
}
