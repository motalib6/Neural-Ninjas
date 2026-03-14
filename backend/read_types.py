import codecs
with codecs.open('type_output.txt', 'r', 'utf-16le') as f:
    text = f.read()
    print(text[text.find('====== TYPE CHECKING ======'):])
