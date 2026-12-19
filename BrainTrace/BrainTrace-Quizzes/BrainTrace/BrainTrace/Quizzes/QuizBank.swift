//
//  QuizBank.swift
//  BrainTrace
//
//  Created by BP-36-201-06 on 19/12/2026.
//

import Foundation

enum QuizBank {

    /// Questions for these settings (the lowest level is the ceiling minus 2).
    static func pool(subject: QuizSubject, ceiling: Int) -> [QuizQuestion] {
        let lowest = max(1, ceiling - 2)
        return all.filter { $0.subject == subject && $0.level >= lowest && $0.level <= ceiling }
    }

    static func poolSize(subject: QuizSubject, ceiling: Int) -> Int {
        pool(subject: subject, ceiling: ceiling).count
    }

    /// Picks a random set, then orders it easiest to hardest so the match builds up.
    static func pick(subject: QuizSubject, ceiling: Int, count: Int) -> [QuizQuestion] {
        let chosen = Array(pool(subject: subject, ceiling: ceiling).shuffled().prefix(count))
        return chosen.sorted { $0.level < $1.level }
    }

    static let all: [QuizQuestion] = logicQuestions + scienceQuestions + otherQuestions

    private static func make(_ subject: QuizSubject, _ level: Int, _ text: String,
                             _ options: [String], _ correct: Int,
                             topic: String, hint: String, why: String, purpose: String) -> QuizQuestion {
        QuizQuestion(subject: subject, level: level, text: text, options: options,
                     correctIndex: correct, hint: hint, why: why, purpose: purpose, topic: topic)
    }

    // MARK: Logic

    private static let logicQuestions: [QuizQuestion] = [
        make(.logic, 1, "All cats are animals. Tom is a cat. What must be true?",
             ["Tom is an animal.", "Tom is a dog.", "All animals are cats.", "Tom is not an animal."], 0,
             topic: "Following a rule",
             hint: "Find the group Tom belongs to, then use the rule about that group.",
             why: "Tom is a cat, and every cat is an animal, so Tom must be an animal.",
             purpose: "SDG 4: follow a rule step by step before drawing a conclusion."),
        make(.logic, 1, "Every library card has a number. Mia has a library card. What must be true?",
             ["Mia's card has a number.", "Mia has many cards.", "Every number is a library card.", "Mia owns a library."], 0,
             topic: "Following a rule",
             hint: "The rule applies to every card, including Mia's.",
             why: "The rule covers every library card, and Mia has one, so hers has a number.",
             purpose: "SDG 4: check whether a rule covers your example."),
        make(.logic, 2, "If it rains, the match is cancelled. The match was not cancelled. What must be true?",
             ["It did not rain.", "It rained.", "The match was played indoors.", "The match was postponed."], 0,
             topic: "If-then reasoning",
             hint: "Rain would always lead to cancellation. What does no cancellation tell you?",
             why: "If it had rained, the match would have been cancelled. It wasn't, so it did not rain.",
             purpose: "SDG 4: work backwards from a result to what must be true."),
        make(.logic, 2, "All volunteers are trained. Some trained people are students. What must be true?",
             ["All volunteers are students.", "Some students are volunteers.",
              "Nothing certain follows about volunteers and students.", "No volunteers are students."], 2,
             topic: "Overlapping groups",
             hint: "The trained students might not be the volunteers.",
             why: "Both groups sit inside “trained,” but the facts don't say they overlap. A link is possible, not guaranteed.",
             purpose: "SDG 4: tell what is certain apart from what is merely possible."),
        make(.logic, 2, "No reptiles are mammals. All snakes are reptiles. What must be true?",
             ["No snakes are mammals.", "Some snakes are mammals.", "All mammals are snakes.", "All reptiles are snakes."], 0,
             topic: "Groups that don't overlap",
             hint: "Snakes sit inside reptiles, and reptiles never overlap with mammals.",
             why: "Snakes are reptiles, and no reptile is a mammal, so no snake is a mammal.",
             purpose: "SDG 4: use group rules to rule things out."),
        make(.logic, 2, "A team wins only if it scores. Team Red did not score. What follows?",
             ["Team Red did not win.", "Team Red lost by a lot.", "Team Blue won.", "Team Red scored later."], 0,
             topic: "“Only if” statements",
             hint: "Scoring is needed for winning.",
             why: "Winning requires scoring. Team Red didn't score, so it could not have won.",
             purpose: "SDG 4: read conditions like “only if” carefully."),
        make(.logic, 3, "Every solar lab is a learning hub. Some learning hubs are rural. What must be true?",
             ["All solar labs are rural.", "Some rural hubs are solar labs.",
              "No certain link between solar labs and rural hubs.", "No solar labs are rural."], 2,
             topic: "Reasoning about access to learning",
             hint: "The rural hubs might be labs, or they might not. Do the facts decide?",
             why: "Both facts are about learning hubs, but they don't say the groups overlap. A possible connection is not a guaranteed one.",
             purpose: "SDG 4: distinguish evidence from assumptions when judging access to education."),
        make(.logic, 3, "If a village has a clinic, it has clean water. Oak village does not have clean water. What follows?",
             ["Oak village has no clinic.", "Oak village has a clinic.", "Oak village will build a clinic soon.", "Every village lacks clean water."], 0,
             topic: "Working backwards",
             hint: "A clinic would guarantee clean water.",
             why: "A clinic would mean clean water. Oak has none, so it cannot have a clinic.",
             purpose: "SDG 6: link services to what a community has or lacks."),
        make(.logic, 3, "Only students with a pass may enter the lab. Sara entered the lab. What must be true?",
             ["Sara has a pass.", "Sara is not a student.", "Every student has a pass.", "Sara forgot her pass."], 0,
             topic: "Access rules",
             hint: "Entering the lab required something.",
             why: "Only students with a pass may enter. Sara entered, so she is a student with a pass.",
             purpose: "SDG 4: understand who a rule lets in, and who it keeps out."),
        make(.logic, 3, "Either the bridge is repaired or the road stays closed. The road is open. What must be true?",
             ["The bridge was repaired.", "The bridge is still broken.", "The road is closed.", "Nothing can be concluded."], 0,
             topic: "Either-or statements",
             hint: "If one choice is false, the other must be true.",
             why: "One of the two had to be true. The road is not closed, so the bridge was repaired.",
             purpose: "SDG 9: reason about infrastructure choices."),
        make(.logic, 4, "Some engineers are artists. All artists are curious. What must be true?",
             ["Some engineers are curious.", "All engineers are curious.", "No engineers are curious.", "All curious people are artists."], 0,
             topic: "Chains of groups",
             hint: "Follow the artists from the engineers into the curious group.",
             why: "Some engineers are artists, and all artists are curious, so those engineers are curious.",
             purpose: "SDG 9: combine facts carefully before concluding."),
        make(.logic, 4, "If the pilot succeeds, the council funds it. If the council funds it, three schools get power. Three schools did not get power. What must be true?",
             ["The pilot did not succeed.", "The council funded it.", "The pilot succeeded but failed later.", "The pilot was never run."], 0,
             topic: "Chains of conditions",
             hint: "Work backwards through both conditions.",
             why: "Success leads to funding, and funding leads to power. No power means no funding, which means the pilot did not succeed.",
             purpose: "SDG 7: trace cause and effect across a project.")
    ]

    // MARK: Science

    private static let scienceQuestions: [QuizQuestion] = [
        make(.science, 1, "Which gas do plants take in for photosynthesis?",
             ["Carbon dioxide", "Oxygen", "Nitrogen", "Helium"], 0,
             topic: "Plants and air",
             hint: "Plants build sugar from this gas.",
             why: "Plants use carbon dioxide, water and light to make sugar, and they release oxygen.",
             purpose: "SDG 13: see how plants help balance the air."),
        make(.science, 1, "What is water falling from clouds called?",
             ["Precipitation", "Evaporation", "Condensation", "Erosion"], 0,
             topic: "The water cycle",
             hint: "It can fall as rain, snow or hail.",
             why: "Rain, snow and hail all fall from clouds as precipitation.",
             purpose: "SDG 6: understand where fresh water comes from."),
        make(.science, 2, "Which energy source is renewable?",
             ["Wind", "Coal", "Natural gas", "Oil"], 0,
             topic: "Energy sources",
             hint: "Think of what nature keeps supplying.",
             why: "Wind keeps blowing, so it renews itself. Coal, gas and oil take millions of years to form.",
             purpose: "SDG 7: tell clean, lasting energy from limited energy."),
        make(.science, 2, "Why does washing hands with soap help stop diseases spreading?",
             ["Soap helps remove germs from the skin", "Soap makes hands warm", "Soap helps germs grow", "Soap changes the color of germs"], 0,
             topic: "Hygiene and health",
             hint: "Think about what soap lifts off your hands.",
             why: "Soap and water lift germs off the skin so they can be rinsed away.",
             purpose: "SDG 3: simple habits protect whole communities."),
        make(.science, 2, "Why does the sea level rise when ice sheets on land melt?",
             ["More water flows into the ocean", "The ocean becomes saltier", "The moon pulls harder", "Fish take up less space"], 0,
             topic: "Climate and oceans",
             hint: "Ice on land is stored water.",
             why: "Ice on land melts into water that runs into the sea, adding to its volume.",
             purpose: "SDG 13: connect warming to changes for coastal communities."),
        make(.science, 2, "A student changes only the amount of water given to plants and measures their height. What is the amount of water in this experiment?",
             ["The variable being changed", "The result", "The conclusion", "The measuring tool"], 0,
             topic: "Fair experiments",
             hint: "It is the one thing the student chooses to vary.",
             why: "The amount of water is what the student deliberately changes, so it is the variable being tested.",
             purpose: "SDG 4: design tests that give fair answers."),
        make(.science, 3, "A river is polluted downstream of a factory but clean upstream. What is the best next step to find the cause?",
             ["Test water samples at several points along the river", "Assume the factory is guilty",
              "Ignore the upstream results", "Wait for the pollution to stop"], 0,
             topic: "Gathering evidence",
             hint: "Evidence first, conclusions second.",
             why: "Testing at several points shows where the pollution enters, which is stronger than guessing.",
             purpose: "SDG 6: protect clean water with evidence, not assumptions."),
        make(.science, 3, "Why is a battery useful for a solar-powered village?",
             ["It stores energy for when the sun is not shining", "It makes the sun brighter",
              "It creates energy from nothing", "It cools the panels"], 0,
             topic: "Storing energy",
             hint: "Think about the evening.",
             why: "Batteries store extra daytime energy so lights and tools still work after dark.",
             purpose: "SDG 7: reliable power needs storage as well as generation."),
        make(.science, 3, "A study shows children who sleep more score higher on tests. What is the safest conclusion?",
             ["Sleep and test scores are linked in this study", "Sleep makes every child's score rise",
              "Tests make children sleep", "Scores never depend on anything"], 0,
             topic: "Link or cause?",
             hint: "Studies like this show a pattern, not proof of cause.",
             why: "The study shows the two go together. It doesn't prove sleep alone causes higher scores.",
             purpose: "SDG 3: read health findings without overclaiming."),
        make(.science, 3, "Why do vaccines protect a community even if not everyone is vaccinated?",
             ["Fewer infected people means the disease spreads less", "Vaccines make the disease stronger",
              "Unvaccinated people become immune by watching", "Diseases stop at the school gate"], 0,
             topic: "Protecting communities",
             hint: "Think about how many people can pass the disease on.",
             why: "When many people are protected, the disease has fewer ways to spread, which also shields people who can't be vaccinated.",
             purpose: "SDG 3: understand how shared choices protect others."),
        make(.science, 4, "Greenhouse gases trap heat. Which statement best explains why more of them warms the planet?",
             ["Less heat escapes to space", "They create heat from nothing", "They block all sunlight", "They cool the oceans"], 0,
             topic: "Climate science",
             hint: "Think about where the heat goes.",
             why: "More greenhouse gas means more of the heat leaving Earth is held in, so the planet warms.",
             purpose: "SDG 13: explain the mechanism behind climate change."),
        make(.science, 4, "A drought-resistant crop gave 20% more yield in a trial on 10 farms. What is the most important question before relying on this?",
             ["Were the farms and conditions similar enough to compare fairly?", "What color are the crops?",
              "Did the farmers like the name?", "Is the result exactly 20%?"], 0,
             topic: "Judging evidence",
             hint: "A fair comparison needs similar conditions.",
             why: "If the farms differed a lot, something else could explain the extra yield. Fair comparison comes first.",
             purpose: "SDG 2: judge agricultural evidence before changing how people farm.")
    ]
    // MARK: Other (general knowledge)

    private static let otherQuestions: [QuizQuestion] = [
        make(.other, 1, "Which planet is known as the Red Planet?",
             ["Mars", "Venus", "Jupiter", "Mercury"], 0,
             topic: "Space",
             hint: "Its soil is rich in iron oxide, the same stuff as rust.",
             why: "Mars looks red because iron-rich dust on its surface has rusted.",
             purpose: ""),
        make(.other, 1, "What is the capital of Japan?",
             ["Tokyo", "Osaka", "Kyoto", "Nagoya"], 0,
             topic: "Geography",
             hint: "It is both the capital and the largest city.",
             why: "Tokyo is the capital and largest city of Japan.",
             purpose: ""),
        make(.other, 2, "What is the largest ocean on Earth?",
             ["Pacific Ocean", "Atlantic Ocean", "Indian Ocean", "Arctic Ocean"], 0,
             topic: "Geography",
             hint: "It stretches from Asia and Australia to the Americas.",
             why: "The Pacific is the largest and deepest ocean. It covers more area than all the land on Earth.",
             purpose: ""),
        make(.other, 2, "Which language has the most native speakers in the world?",
             ["Mandarin Chinese", "English", "Spanish", "Hindi"], 0,
             topic: "Languages",
             hint: "Think about the world's most populous countries.",
             why: "Mandarin Chinese has more native speakers than any other language.",
             purpose: ""),
        make(.other, 3, "Which of these numbers is a prime number?",
             ["29", "27", "33", "39"], 0,
             topic: "Numbers",
             hint: "A prime can only be divided evenly by 1 and itself. Try dividing each number by 3.",
             why: "29 has no divisors except 1 and itself. 27, 33 and 39 can all be divided by 3.",
             purpose: ""),
        make(.other, 3, "Roughly how long does sunlight take to reach Earth?",
             ["About 8 minutes", "About 8 seconds", "About 8 hours", "About 8 days"], 0,
             topic: "Space",
             hint: "Light is fast, but the Sun is about 150 million kilometers away.",
             why: "Light covers that distance in around eight minutes.",
             purpose: ""),
        make(.other, 4, "A shirt costs $40. It is reduced by 25%, and then the new price is raised by 25%. What is the final price?",
             ["$37.50", "$40", "$35", "$30"], 0,
             topic: "Percentages",
             hint: "The second 25% is taken from the reduced price, not from $40.",
             why: "25% off makes it $30. Adding 25% of $30 ($7.50) gives $37.50.",
             purpose: ""),
        make(.other, 4, "Which statement about the Moon is true?",
             ["The same side always faces Earth", "It has no gravity", "It makes its own light", "It is larger than Earth"], 0,
             topic: "Space",
             hint: "The Moon spins once for every trip around Earth.",
             why: "The Moon rotates once per orbit, so the same side always faces us.",
             purpose: "")
    ]
}
