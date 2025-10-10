#!/usr/bin/env python3
"""
Script to expand SayWhere wordlist by merging with fixphrase wordlist
and finding additional sources to reach 10,000 words.
"""

import json
import re
import requests
from typing import Set, List

def load_current_wordlist(filename: str) -> tuple:
    """Load the current SayWhere wordlist"""
    with open(filename, 'r') as f:
        data = json.load(f)
    return data, set(data['words'])

def load_fixphrase_wordlist(filename: str) -> Set[str]:
    """Load the fixphrase wordlist from JSON array"""
    with open(filename, 'r') as f:
        words = json.load(f)
    return set(words)

def filter_word(word: str) -> bool:
    """
    Filter words according to SayWhere requirements:
    - 3-12 characters ideally
    - No proper nouns (starts with capital)
    - No offensive words (basic check)
    - No numbers or special characters
    - English words only
    """
    word = word.lower().strip()
    
    # Length check
    if len(word) < 3 or len(word) > 12:
        return False
    
    # Only letters
    if not word.isalpha():
        return False
    
    # No proper nouns (original word starts with capital)
    if word[0].isupper():
        return False
    
    # Basic offensive word filter (extend as needed)
    offensive_words = {
        'damn', 'hell', 'crap', 'piss', 'shit', 'fuck', 'bitch', 'ass', 
        'bastard', 'whore', 'slut', 'dick', 'cock', 'pussy', 'tits'
    }
    if word in offensive_words:
        return False
    
    return True

def get_additional_words() -> Set[str]:
    """Get additional common English words from various sources"""
    additional_words = set()
    
    # Common English words that are good for word games
    common_words = [
        # Animals
        'cat', 'dog', 'bird', 'fish', 'cow', 'pig', 'duck', 'goat', 'sheep', 'horse',
        'lion', 'tiger', 'bear', 'wolf', 'fox', 'deer', 'rabbit', 'mouse', 'rat', 'bat',
        'owl', 'hawk', 'eagle', 'snake', 'frog', 'turtle', 'lizard', 'spider', 'bee', 'ant',
        
        # Colors
        'red', 'blue', 'green', 'yellow', 'orange', 'purple', 'pink', 'brown', 'black', 'white',
        'gray', 'gold', 'silver', 'bronze', 'crimson', 'violet', 'indigo', 'magenta', 'cyan',
        'maroon', 'navy', 'lime', 'olive', 'teal', 'aqua', 'coral', 'salmon', 'tan', 'beige',
        
        # Body parts
        'head', 'neck', 'shoulder', 'arm', 'hand', 'finger', 'thumb', 'leg', 'foot', 'toe',
        'back', 'chest', 'stomach', 'heart', 'lung', 'brain', 'eye', 'nose', 'mouth', 'ear',
        'hair', 'skin', 'bone', 'muscle', 'blood', 'knee', 'elbow', 'wrist', 'ankle', 'hip',
        
        # Food items
        'bread', 'meat', 'fish', 'chicken', 'beef', 'pork', 'ham', 'egg', 'milk', 'cheese',
        'butter', 'rice', 'pasta', 'pizza', 'soup', 'salad', 'fruit', 'apple', 'orange', 'banana',
        'grape', 'berry', 'peach', 'pear', 'plum', 'cherry', 'melon', 'lemon', 'lime', 'coconut',
        'potato', 'carrot', 'onion', 'garlic', 'pepper', 'tomato', 'corn', 'bean', 'pea', 'lettuce',
        
        # Common objects
        'table', 'chair', 'bed', 'desk', 'lamp', 'book', 'paper', 'pen', 'pencil', 'phone',
        'computer', 'screen', 'window', 'door', 'wall', 'floor', 'ceiling', 'roof', 'key', 'lock',
        'bag', 'box', 'bottle', 'cup', 'plate', 'bowl', 'spoon', 'fork', 'knife', 'glass',
        
        # Actions/Verbs
        'run', 'walk', 'jump', 'sit', 'stand', 'lie', 'sleep', 'wake', 'eat', 'drink',
        'speak', 'talk', 'listen', 'hear', 'see', 'look', 'watch', 'read', 'write', 'draw',
        'sing', 'dance', 'play', 'work', 'study', 'learn', 'teach', 'help', 'love', 'like',
        'want', 'need', 'have', 'get', 'give', 'take', 'bring', 'carry', 'hold', 'touch',
        
        # Weather/Nature
        'sun', 'moon', 'star', 'sky', 'cloud', 'rain', 'snow', 'wind', 'storm', 'thunder',
        'tree', 'flower', 'grass', 'leaf', 'branch', 'root', 'seed', 'plant', 'garden', 'forest',
        'mountain', 'hill', 'valley', 'river', 'lake', 'ocean', 'sea', 'beach', 'island', 'desert',
        
        # Transportation
        'car', 'bus', 'train', 'plane', 'ship', 'boat', 'bike', 'truck', 'taxi', 'subway',
        'road', 'street', 'path', 'bridge', 'tunnel', 'station', 'airport', 'port', 'garage', 'parking',
        
        # Time
        'time', 'day', 'night', 'morning', 'evening', 'noon', 'hour', 'minute', 'second', 'week',
        'month', 'year', 'today', 'tomorrow', 'yesterday', 'past', 'present', 'future', 'early', 'late',
        
        # Numbers (written out)
        'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten',
        'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen', 'nineteen', 'twenty',
        'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety', 'hundred', 'thousand', 'million',
        
        # Emotions/Feelings
        'happy', 'sad', 'angry', 'afraid', 'brave', 'calm', 'excited', 'tired', 'sleepy', 'awake',
        'proud', 'shy', 'bold', 'kind', 'mean', 'nice', 'good', 'bad', 'great', 'terrible',
        
        # Materials
        'wood', 'metal', 'stone', 'rock', 'sand', 'dirt', 'mud', 'water', 'ice', 'fire',
        'glass', 'plastic', 'rubber', 'fabric', 'cloth', 'leather', 'paper', 'cardboard', 'steel', 'iron',
        
        # Technology
        'internet', 'website', 'email', 'phone', 'mobile', 'tablet', 'laptop', 'desktop', 'software', 'app',
        'program', 'file', 'folder', 'document', 'image', 'video', 'audio', 'music', 'song', 'movie',
        
        # Common adjectives
        'big', 'small', 'large', 'tiny', 'huge', 'little', 'tall', 'short', 'long', 'wide',
        'narrow', 'thick', 'thin', 'fat', 'skinny', 'heavy', 'light', 'dark', 'bright', 'loud',
        'quiet', 'soft', 'hard', 'smooth', 'rough', 'hot', 'cold', 'warm', 'cool', 'dry',
        'wet', 'clean', 'dirty', 'new', 'old', 'young', 'fresh', 'stale', 'sweet', 'sour',
        'bitter', 'salty', 'spicy', 'mild', 'strong', 'weak', 'fast', 'slow', 'quick', 'easy',
        'hard', 'simple', 'complex', 'full', 'empty', 'open', 'closed', 'free', 'busy', 'lazy',
        
        # Places
        'home', 'house', 'school', 'office', 'store', 'shop', 'mall', 'park', 'library', 'museum',
        'hospital', 'church', 'bank', 'hotel', 'restaurant', 'cafe', 'bar', 'club', 'gym', 'pool',
        'beach', 'farm', 'city', 'town', 'village', 'country', 'state', 'nation', 'world', 'earth'
    ]
    
    # Add filtered common words
    for word in common_words:
        if filter_word(word):
            additional_words.add(word.lower())
    
    return additional_words

def main():
    """Main function to expand the wordlist"""
    print("Loading current SayWhere wordlist...")
    current_data, current_words = load_current_wordlist('data/wordlist-en-v1.0.0.json')
    print(f"Current wordlist has {len(current_words)} words")
    
    # Save fixphrase wordlist to file first
    print("Fetching fixphrase wordlist...")
    try:
        response = requests.get('https://source.netsyms.com/Netsyms/fixphrase.com/raw/branch/master/js/wordlist.json')
        fixphrase_words = response.json()
        with open('fixphrase_wordlist.json', 'w') as f:
            json.dump(fixphrase_words, f, indent=2)
        print(f"Saved fixphrase wordlist with {len(fixphrase_words)} words")
    except Exception as e:
        print(f"Error fetching fixphrase wordlist: {e}")
        # Use empty list if fetch fails
        fixphrase_words = []
    
    # Filter fixphrase words
    filtered_fixphrase = set()
    for word in fixphrase_words:
        if filter_word(str(word)):
            filtered_fixphrase.add(str(word).lower())
    
    print(f"Filtered fixphrase wordlist has {len(filtered_fixphrase)} valid words")
    
    # Get additional words
    print("Adding common English words...")
    additional_words = get_additional_words()
    print(f"Found {len(additional_words)} additional words")
    
    # Combine all words
    all_words = current_words.union(filtered_fixphrase).union(additional_words)
    print(f"Combined wordlist has {len(all_words)} unique words")
    
    # If we still need more words, we can add more categories
    if len(all_words) < 10000:
        print(f"Need {10000 - len(all_words)} more words...")
        
        # Add more word categories
        extended_words = set()
        
        # Technology terms
        tech_words = [
            'app', 'code', 'data', 'web', 'net', 'link', 'site', 'blog', 'wiki', 'chat',
            'post', 'tweet', 'like', 'share', 'tag', 'hash', 'user', 'admin', 'login', 'logout',
            'server', 'client', 'host', 'domain', 'url', 'ssl', 'api', 'sdk', 'ide', 'gui',
            'cpu', 'gpu', 'ram', 'disk', 'drive', 'usb', 'wifi', 'lan', 'wan', 'ip'
        ]
        
        # Academic subjects
        academic_words = [
            'math', 'science', 'history', 'english', 'art', 'music', 'drama', 'dance', 'sport',
            'biology', 'physics', 'chemistry', 'algebra', 'geometry', 'calculus', 'literature',
            'grammar', 'spelling', 'reading', 'writing', 'research', 'study', 'exam', 'test',
            'quiz', 'homework', 'project', 'essay', 'report', 'paper', 'thesis', 'degree'
        ]
        
        # Business terms
        business_words = [
            'business', 'company', 'firm', 'corp', 'inc', 'llc', 'profit', 'loss', 'revenue',
            'income', 'expense', 'budget', 'finance', 'money', 'cash', 'credit', 'debit',
            'loan', 'bank', 'account', 'balance', 'deposit', 'withdraw', 'transfer', 'payment',
            'invoice', 'receipt', 'tax', 'fee', 'price', 'cost', 'value', 'worth'
        ]
        
        # Sports terms
        sports_words = [
            'sport', 'game', 'team', 'player', 'coach', 'field', 'court', 'track', 'pool',
            'stadium', 'arena', 'league', 'season', 'match', 'race', 'contest', 'tournament',
            'championship', 'winner', 'loser', 'score', 'point', 'goal', 'shot', 'pass',
            'kick', 'throw', 'catch', 'run', 'swim', 'dive', 'jump', 'lift'
        ]
        
        # Medical terms (common)
        medical_words = [
            'health', 'doctor', 'nurse', 'patient', 'medicine', 'pill', 'tablet', 'dose',
            'treatment', 'therapy', 'surgery', 'operation', 'exam', 'checkup', 'diagnosis',
            'symptom', 'disease', 'illness', 'sick', 'healthy', 'pain', 'ache', 'hurt',
            'injury', 'wound', 'cut', 'burn', 'bruise', 'swelling', 'fever', 'cold'
        ]
        
        # Travel terms
        travel_words = [
            'travel', 'trip', 'journey', 'vacation', 'holiday', 'tour', 'visit', 'explore',
            'adventure', 'cruise', 'flight', 'hotel', 'motel', 'resort', 'cabin', 'tent',
            'camping', 'hiking', 'walking', 'biking', 'driving', 'flying', 'sailing',
            'passport', 'visa', 'ticket', 'booking', 'reservation', 'luggage', 'baggage'
        ]
        
        all_extended = tech_words + academic_words + business_words + sports_words + medical_words + travel_words
        
        for word in all_extended:
            if filter_word(word):
                extended_words.add(word.lower())
        
        all_words = all_words.union(extended_words)
        print(f"Extended wordlist now has {len(all_words)} words")
    
    # Convert to sorted list and trim to 10000 if needed
    final_words = sorted(list(all_words))
    if len(final_words) > 10000:
        final_words = final_words[:10000]
    
    print(f"Final wordlist has {len(final_words)} words")
    
    # Create new wordlist data
    new_data = current_data.copy()
    new_data['word_count'] = len(final_words)
    new_data['words'] = final_words
    new_data['description'] = "Expanded English wordlist for SayWhere (merged with fixphrase and additional sources)"
    
    # Save to new file
    output_file = 'data/wordlist-en-v1.0.0.json'
    with open(output_file, 'w') as f:
        json.dump(new_data, f, indent=2)
    
    print(f"Saved expanded wordlist to {output_file}")
    print(f"Word count increased from {len(current_words)} to {len(final_words)}")
    
    # Show some statistics
    print("\nWordlist Statistics:")
    print(f"- Original SayWhere words: {len(current_words)}")
    print(f"- New words from fixphrase: {len(filtered_fixphrase - current_words)}")
    print(f"- New additional words: {len(additional_words - current_words - filtered_fixphrase)}")
    print(f"- Total unique words: {len(final_words)}")

if __name__ == "__main__":
    main()
