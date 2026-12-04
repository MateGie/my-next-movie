import Foundation

nonisolated struct MovieFilters: Codable, Equatable {
    let genreIds: [Int]
    let fromYear: Int
    let toYear: Int
    let people: [String]
    let keywords: [String]
    let title: String
}

let noYear = 0
let earliestMovieYear = 1880
let yearsAheadOfToday = 5
let maxFilterValues = 3
let noMovieFilters = MovieFilters(
    genreIds: [],
    fromYear: noYear,
    toYear: noYear,
    people: [],
    keywords: [],
    title: ""
)

func validatedFilters(_ filters: MovieFilters, currentYear: Int) -> MovieFilters {
    let latestMovieYear = currentYear + yearsAheadOfToday
    var fromYear = validYear(filters.fromYear, latestMovieYear: latestMovieYear)
    var toYear = validYear(filters.toYear, latestMovieYear: latestMovieYear)
    if fromYear != noYear, toYear != noYear, fromYear > toYear {
        swap(&fromYear, &toYear)
    }

    return MovieFilters(
        genreIds: uniqueValues(
            filters.genreIds.filter {
                positionInGenreTable($0) != genreNotInTable
            }),
        fromYear: fromYear,
        toYear: toYear,
        people: cleanNames(filters.people),
        keywords: cleanNames(filters.keywords),
        title: filters.title.trimmingCharacters(in: .whitespacesAndNewlines)
    )
}

func hasAnyFilter(_ filters: MovieFilters) -> Bool {
    !filters.genreIds.isEmpty
        || filters.fromYear != noYear
        || filters.toYear != noYear
        || !filters.people.isEmpty
        || !filters.keywords.isEmpty
        || !filters.title.isEmpty
}

func moviesMatchingFilters(_ movies: [Movie], _ filters: MovieFilters) -> [Movie] {
    movies.filter { movieMatchesFilters($0, filters) }
}

private func movieMatchesFilters(_ movie: Movie, _ filters: MovieFilters) -> Bool {
    if !filters.genreIds.isEmpty && !filters.genreIds.contains(where: movie.genreIds.contains) {
        return false
    }
    guard filters.fromYear != noYear || filters.toYear != noYear else { return true }
    guard let year = Int(releaseYear(movie)) else { return false }
    if filters.fromYear != noYear, year < filters.fromYear {
        return false
    }
    if filters.toYear != noYear, year > filters.toYear {
        return false
    }
    return true
}

func filtersSummary(_ filters: MovieFilters) -> String {
    var parts = filters.genreIds.map(genreName)
    let yearRange = yearRangeText(fromYear: filters.fromYear, toYear: filters.toYear)
    if !yearRange.isEmpty {
        parts.append(yearRange)
    }
    parts.append(contentsOf: filters.people)
    parts.append(contentsOf: filters.keywords)
    if !filters.title.isEmpty {
        parts.append(filters.title)
    }
    return parts.joined(separator: textSeparator)
}

func yearRangeText(fromYear: Int, toYear: Int) -> String {
    if fromYear == noYear, toYear == noYear {
        return ""
    }
    if fromYear == noYear {
        return "up to \(toYear)"
    }
    if toYear == noYear {
        return "\(fromYear) or later"
    }
    if fromYear == toYear {
        return String(fromYear)
    }
    return "\(fromYear)\u{2013}\(toYear)"
}

func yearOfToday() -> Int {
    Calendar.current.component(.year, from: .now)
}

private func validYear(_ year: Int, latestMovieYear: Int) -> Int {
    guard year >= earliestMovieYear, year <= latestMovieYear else { return noYear }
    return year
}

private func cleanNames(_ names: [String]) -> [String] {
    var seen = Set<String>()
    var result: [String] = []
    for name in names {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = trimmedName.lowercased()
        guard !trimmedName.isEmpty, seen.insert(key).inserted else { continue }
        result.append(trimmedName)
        if result.count == maxFilterValues {
            break
        }
    }
    return result
}

private func uniqueValues(_ values: [Int]) -> [Int] {
    var seen = Set<Int>()
    var result: [Int] = []
    for value in values where seen.insert(value).inserted {
        result.append(value)
        if result.count == maxFilterValues {
            break
        }
    }
    return result
}
