import Foundation

/// Every Leander ISD campus, from leanderisd.org/schools.
extension Catalog {
    static func school(id: String?) -> School? {
        schools.first { $0.id == id }
    }

    private static func campus(_ id: String, _ name: String, _ level: SchoolLevel, _ url: String) -> School {
        School(id: id, name: name, level: level, url: link(url))
    }

    static let schools: [School] = [
        campus("akin", "Akin Elementary School", .elementary, "https://akin.leanderisd.org"),
        campus("bagdad", "Bagdad Elementary School", .elementary, "https://bagdad.leanderisd.org"),
        campus("bhc", "Block House Creek Elementary School", .elementary, "https://bhc.leanderisd.org"),
        campus("camacho", "Camacho Elementary School", .elementary, "https://camacho.leanderisd.org"),
        campus("cox", "Cox Elementary School", .elementary, "https://cox.leanderisd.org"),
        campus("cypress", "Cypress Elementary School", .elementary, "https://cypress.leanderisd.org"),
        campus("dce", "Deer Creek Elementary School", .elementary, "https://dce.leanderisd.org"),
        campus("giddens", "Giddens Elementary School", .elementary, "https://giddens.leanderisd.org"),
        campus("grandviewhills", "Grandview Hills Elementary School", .elementary, "https://grandviewhills.leanderisd.org"),
        campus("hisle", "Hisle Elementary School", .elementary, "https://hisle.leanderisd.org"),
        campus("knowles", "Knowles Elementary School", .elementary, "https://knowles.leanderisd.org"),
        campus("larkspur", "Larkspur Elementary School", .elementary, "https://larkspur.leanderisd.org"),
        campus("lwb", "Laura Welch Bush Elementary School", .elementary, "https://lwb.leanderisd.org"),
        campus("mason", "Mason Elementary School", .elementary, "https://mason.leanderisd.org"),
        campus("naumann", "Naumann Elementary School", .elementary, "https://naumann.leanderisd.org"),
        campus("north", "North Elementary School", .elementary, "https://north.leanderisd.org"),
        campus("parkside", "Parkside Elementary School", .elementary, "https://parkside.leanderisd.org"),
        campus("plain", "Plain Elementary School", .elementary, "https://plain.leanderisd.org"),
        campus("phe", "Pleasant Hill Elementary School", .elementary, "https://phe.leanderisd.org"),
        campus("reagan", "Reagan Elementary School", .elementary, "https://reagan.leanderisd.org"),
        campus("reed", "Reed Elementary School", .elementary, "https://reed.leanderisd.org"),
        campus("riverplace", "River Place Elementary School", .elementary, "https://riverplace.leanderisd.org"),
        campus("riverridge", "River Ridge Elementary School", .elementary, "https://riverridge.leanderisd.org"),
        campus("rutledge", "Rutledge Elementary School", .elementary, "https://rutledge.leanderisd.org"),
        campus("steiner", "Steiner Ranch Elementary School", .elementary, "https://steiner.leanderisd.org"),
        campus("tarvin", "Tarvin Elementary School", .elementary, "https://tarvin.leanderisd.org"),
        campus("westside", "Westside Elementary School", .elementary, "https://westside.leanderisd.org"),
        campus("whitestone", "Whitestone Elementary School", .elementary, "https://whitestone.leanderisd.org"),
        campus("winkley", "Winkley Elementary School", .elementary, "https://winkley.leanderisd.org"),
        campus("crms", "Canyon Ridge Middle School", .middle, "https://crms.leanderisd.org"),
        campus("cpms", "Cedar Park Middle School", .middle, "https://cpms.leanderisd.org"),
        campus("dms", "Danielson Middle School", .middle, "https://dms.leanderisd.org"),
        campus("fpms", "Four Points Middle School", .middle, "https://fpms.leanderisd.org"),
        campus("hms", "Henry Middle School", .middle, "https://hms.leanderisd.org"),
        campus("lms", "Leander Middle School", .middle, "https://lms.leanderisd.org"),
        campus("rbms", "Running Brushy Middle School", .middle, "https://rbms.leanderisd.org"),
        campus("fsms", "Stiles Middle School", .middle, "https://fsms.leanderisd.org"),
        campus("wms", "Wiley Middle School", .middle, "https://wms.leanderisd.org"),
        campus("cphs", "Cedar Park High School", .high, "https://cphs.leanderisd.org"),
        campus("ghs", "Glenn High School", .high, "https://ghs.leanderisd.org"),
        campus("lhs", "Leander High School", .high, "https://lhs.leanderisd.org"),
        campus("rhs", "Rouse High School", .high, "https://rhs.leanderisd.org"),
        campus("vhs", "Vandegrift High School", .high, "https://vhs.leanderisd.org"),
        campus("vrhs", "Vista Ridge High School", .high, "https://vrhs.leanderisd.org"),
        campus("fsec", "Faubion School for Early Childhood", .other, "https://fsec.leanderisd.org"),
        campus("geiger", "Geiger Compass Center", .other, "https://www.leanderisd.org/transitionplanning_18transitionservices/"),
        campus("echs", "Early College High School", .other, "https://echs.leanderisd.org"),
        campus("nhhs", "New Hope High School", .other, "https://nhhs.leanderisd.org"),
        campus("leo", "LEO Center", .other, "https://leo.leanderisd.org"),
    ]
}
