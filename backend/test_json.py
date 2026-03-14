import json
import codecs

data = ""
with codecs.open('output.txt', 'r', 'utf-16le') as f:
    text = f.read()
    json_str_idx = text.find('JSON: ')
    if json_str_idx != -1:
        data = text[json_str_idx+6:].replace("'", '"')
        # Since python's dict print uses single quotes, parsing it directly as json might fail if there are booleans.
        import ast
        try:
            val = ast.literal_eval(text[json_str_idx+6:].strip())
            
            # Now let's print all types of fields that flutter parses to find the List that should be String
            print("Pest confidence:", type(val.get('pest_result', {}).get('confidence')))
            print("Actions type:", type(val.get('recommendations', {}).get('recommendations', [])))
            for act in val.get('recommendations', {}).get('recommendations', []):
                for k, v in act.items():
                    if isinstance(v, list):
                        print(f"FOUND LIST in action[{k}]: {v}")
                        
            for risk in val.get('weather_result', {}).get('risks', []):
                for k,v in risk.items():
                    if isinstance(v, list):
                        print(f"FOUND LIST in risk[{k}]: {v}")
                        
        except Exception as e:
            print(f"AST parse error: {e}")
