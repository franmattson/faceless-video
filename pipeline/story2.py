"""In This Town: everyone has a number of lies left. Part 1. Visual-agnostic: scene names are hints for footage."""
SPEAKER = 800
LENGTH = 0.88
TITLE = "In This Town, You Only Get 100 Lies. Part 1"
STORY = [
    ("In this town, every person is born with a number on their wrist.", ["town"], 0),
    ("It's how many lies you have left. For your whole life.", ["town"], 0),
    ("Most babies start with one hundred.", ["town"], 0),
    ("Every time you lie, the number goes down by one. You can feel it. A little sting, like a bee.", ["street"], 0),
    ("So people here are careful. Kids learn early. You don't waste a lie on homework. You don't waste a lie on telling your mom you brushed your teeth.", ["school"], 0),
    ("You save them. For things that matter.", ["street"], 0),
    ("My grandpa died with ninety six lies left. Everyone said he was the most honest man in town.", ["house"], 0),
    ("But nobody ever asks the real question.", ["town"], 0),
    ("What happens when you hit zero?", ["town"], 0),
    ("There's a house at the end of Maple Street where all the zeros live.", ["house"], 0),
    ("The curtains are always closed. The lights are always on. And nobody in that house has said a single word in years.", ["house"], 0),
    ("Not because they can't. Because the next thing they say has to be true. No matter what.", ["house"], 0),
    ("And the truth, in this town, is dangerous.", ["street"], 0),
    ("Last Tuesday, I was walking home from school, and I looked down at my wrist.", ["street"], 0),
    ("It said one.", ["street"], 0),
    ("I'm sixteen. I've told maybe ten lies in my whole life. I counted. I always count.", ["school"], 0),
    ("So where did the other eighty nine go?", ["town"], 0),
    ("I went home and asked my mom. She looked at my wrist, and her face went white.", ["house"], 0),
    ("She said, sweetie, I don't know what happened.", ["house"], 0),
    ("And right as she said it, the number on her wrist went down.", ["house"], 0),
    ("She was lying.", ["house"], 0),
    ("That night, I heard her on the phone in the kitchen. She was whispering.", ["house"], 0),
    ("She said, she's at one. We have to tell her before she finds out on her own.", ["house"], 0),
    ("Then someone knocked on our front door.", ["house"], 3),
    ("I looked through the window. The curtains across the street were open for the first time in years.", ["street"], 0),
    ("And every single person from the house on Maple Street was standing on our lawn.", ["street"], 0),
    ("Comment part two if you want to know what they came to say.", ["town"], 0),
]
HIGHLIGHT = {"lies", "lie", "lie,", "zero?", "zeros", "one.", "one", "hundred.", "true.", "dangerous.", "lying.", "knocked", "wrist.", "wrist", "two", "maple"}
CAPTION_MODE = "word"
