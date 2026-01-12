
require 'securerandom'
NUM_PAT = /[1-9]\d*|0/

# Available opcodes for our VM
PRINT_OP = "PRINT"
PUSH_OP = "PUSH"
ADD_OP = "ADD"
SUB_OP = "SUB"
MUL_OP = "MUL"
JZ_OP ="JZ"
JMP_OP= "JMP"
LABEL_OP ="LABEL"
STORE_OP ="STORE"
LOAD_OP ="LOAD"

class AST
  attr_accessor :op, :parent, :args
  def initialize(op, parent)
    @op = op
    @parent = parent
    @args = []
  end
  def add_arg(x)
    #add a child node to AST node
    @args.push(x)
  end
  def to_s
    s = "(" + @op
    @args.each do |arg|
      if arg.is_a?(Array)
        # Handle bindings array specially
        if arg[0].is_a?(Array)
          # Multiple bindings: [[name, expr], [name, expr]]
          s += " ("
          arg.each_with_index do |binding, idx|
            s += " " if idx > 0
            s += "[#{binding[0]} #{binding[1]}]"
          end
          s += ")"
        else
          # Single binding stored as flat array
          s += " [#{arg.join(' ')}]"
        end
      else
        s += " " + arg.to_s
      end
    end
    s + ")"
  end
  # recursively evaluates the AST, used for the interpreter
  def evaluate
    case @op
    when 'println'
      v = @args[0]
      v = v.evaluate if v.is_a?(AST) # if v is an AST -> evaluate it 
      # ex: println (+ 2 4) => before printing, we need evaluate 2 + 4 = 6 
      # ex :println 4 => v is not a AST => print 5

      #if variable is printed
      if v.is_a?(String)&& $environment && $environment.key?(v)
        #look in the environment
        v = $environment[v]
      end
      puts v
    when 'var'
      name = @args[0]
      if $environment && $environment.key?(name)
        return $environment[name]
      else
        raise "Undefined variable: #{name}"
      end
    when '+'
      sum = 0
      @args.each do |x|
        x = x.evaluate if x.is_a?(AST)
        sum += x
      end
      return sum
    when '-'
      diff = @args[0]
      diff = diff.evaluate if diff.is_a?(AST) # if diff is an AST, evaluate it to get numeric value
      # ex : (- (* 3 4) 4) => @args[0] => (* 3 4) not just a number -> need to be evaluated
      args_tail = @args.slice(1, args.length-1) # take the rest args except for the first one
      args_tail.each do |x|
        x = x.evaluate if x.is_a?(AST)
        diff -= x
      end
      return diff
    when '*'
      prod = 1
      @args.each do |x|
        x = x.evaluate if x.is_a?(AST)
        prod *= x
      end
      return prod
    when 'if'
      cond = @args[0]
      thn  = @args[1]
      els  = @args[2]
    
      cond = cond.evaluate if cond.is_a?(AST)
    
      if cond
        thn = thn.evaluate if thn.is_a?(AST)
        return thn
      else
        els = els.evaluate if els.is_a?(AST)
        return els
      end   
    
    when 'boolean'
      return @args[0]
    
    # form of let:
    # let (x 5) body)
    # let ((x 6) (y 4)) body)
    when 'let'
      bindings= @args[0] # get list of bindings, e.g (x 6) (y 42)
      body = @args[1]
      old_env = $environment || {}
      $environment =  old_env.dup

      bindings.each do |name,expr|
        val = expr.is_a?(AST) ? expr.evaluate : expr
        $environment[name] = val
      end
      result = body.evaluate
      #now we restore previous environment
      $environment = old_env
      return result

    else
      raise "Unrecognized op '#{@op}'"
    end
  end
  # recursively compiles the AST to bytecode, used for the compiler
  #return an array of instructions for VM. Ex: ["PUSH 5", "PUSH 3", "ADD", "PRINT"]
  def to_bytecode
    bytecode = []
    case @op
    when 'println'
      comp_arg(@args[0], bytecode)
      bytecode.push(PRINT_OP)
    
    when 'var'
      name = @args[0]
      bytecode.push("#{LOAD_OP} #{name}")
    when '+'
      comp_arg(@args[0], bytecode)
      @args[1..].each do |arg|
        comp_arg(arg, bytecode)
        bytecode.push(ADD_OP)
      end
      
    when '-'
      comp_arg(@args[0], bytecode)
    
      @args[1..].each do |arg|
        comp_arg(arg, bytecode)
        bytecode.push(SUB_OP)
      end
    when '*'
      comp_arg(@args[0], bytecode)
    
      @args[1..].each do |arg|
        comp_arg(arg, bytecode)
        bytecode.push(MUL_OP)
      end
    when 'boolean'
      val = @args[0]
      if val== true || val == '#t'
        bytecode.push("#{PUSH_OP} #{1}")
      else
        bytecode.push("#{PUSH_OP} #{0}")
      end
    when 'if' # (if cond then-expr else-expr)
      cond = @args[0]
      thn  = @args[1]
      els  = @args[2]
      #to avoid collision when there are multiple if statements, we need these branches are unique
      else_label = "else_#{SecureRandom.hex(4)}" # if condition false -> jump to else_label
      end_label = "endif_#{SecureRandom.hex(4)}" # skip else branch -> jump to end_label
      
      #compile line by line
      # cond branch
      comp_arg(cond, bytecode) #covert to bytecode
      bytecode.push("#{JZ_OP} #{else_label}")
      # then branch
      bytecode.concat(thn.to_bytecode)
      bytecode.push("#{JMP_OP} #{end_label}") #skip else block 

      bytecode.push("#{LABEL_OP} #{else_label}")
      # else branch
      bytecode.concat(els.to_bytecode)
      
      #end block
      bytecode.push("#{LABEL_OP} #{end_label}")
    when 'let'
      bindings = @args[0]
      body = @args[1]
      
      
      # bindings is now an array of [name, expr] pairs
      bindings.each do |name, expr|
        
        
        if expr.is_a?(AST)
          bytecode.concat(expr.to_bytecode)
        else
          bytecode.push("#{PUSH_OP} #{expr}")
        end
        bytecode.push("#{STORE_OP} #{name}")
      end
      

      bytecode.concat(body.to_bytecode)
    else
      raise "Unrecognized op '#{@op}'"
    end
    bytecode # Returning bytecode
  end
  private # Unlike Java, this means that *all* of the following functions in AST are private.
  #all functions after this point are private (everything not only this function)
  #the function takes one argument (v) in an AST node (number or AST)
  def comp_arg(v, bytecode)
    if v.is_a?(Integer)
      bytecode.push("#{PUSH_OP} #{v}")
    elsif v == '#t'
      bytecode.push("#{PUSH_OP} 1")
    elsif v == '#f'
      bytecode.push("#{PUSH_OP} 0")
    elsif v.is_a?(String)
      # String could be a variable name - load it
      bytecode.push("#{LOAD_OP} #{v}")
    else
      # It's an AST node - recursively compile it
      bytecode.concat(v.to_bytecode)
    end
  end
end

# Responsible for parsing the source code, either for the interpreter or the compiler
class Parser
  def parse(file)
    asts = []
    File.open(file, "r") do |file|
      file.each_line do |ln|
        asts.push(parse_line(ln))
      end
    end
    asts # Returning the ASTs
  end
  private # Unlike Java, this means that *all* of the following functions in AST are private.
  # String -> tokens
  def tokenize_line(line)
    # Adding spaces around parens to make tokenization trivial.
    line.gsub!(/([\[\]\(\)])/,' \1 ') # space around all delimiters
    line.gsub!(/\]\[/, '] [')    
    line.split

  end
  # [token] -> [AST]
  def parse_line(line)
    tokens = tokenize_line(line)
    ast = nil
    stack = []
    root = nil
    i = 0
    
    # Track when we're parsing let bindings
    let_node = nil
    current_binding = nil
    bindings_list = []
    while i < tokens.length
      case tokens[i]
      when '('
        
        # If we have pending bindings, add them before processing the body
        if let_node && !bindings_list.empty? && let_node.args.empty?
          let_node.add_arg(bindings_list)
          bindings_list = []
        else
          puts "NOT adding bindings"
        end
        
        # Check if next token is '[' - if so, don't create an AST node
    
        if tokens[i+1] == '['
     
          stack.push(ast) if ast
        else
          # THIS SHOULD RUN FOR 'println'
        
          new_node = AST.new(tokens[i+1], ast)

          ast.add_arg(new_node) if ast
          
          
          stack.push(ast) if ast
          ast = new_node

          root ||= ast
          
          if tokens[i+1] == 'let'
            let_node = ast
            bindings_list = []
          end
          
          i += 1
        end
      
      when ')'
        ast = stack.pop
      when '['
  
        if let_node
          # Start a new binding
          current_binding = []
          
        else
          puts "let_node is nil"
         
        end
      when ']'
       
        if let_node && current_binding
          # Finish this binding and add it to the list
          bindings_list.push(current_binding)
          
          current_binding = nil
        end
      when NUM_PAT
        if current_binding
          current_binding.push(tokens[i].to_i)
        else
          ast&.add_arg(tokens[i].to_i)
        end
      when /^[a-zA-Z_]\w*$/
        if current_binding
          current_binding.push(tokens[i])
        else
          # Check if this is right after bindings in a let
          if let_node && ast && ast.op == 'let' && ast.args.empty?
            # This shouldn't happen with bracket syntax, but just in case
            ast.add_arg(tokens[i])
          else
            ast&.add_arg(tokens[i])
          end
        end
      when '#t', '#f'
        if current_binding
          current_binding.push(tokens[i])
        else
          ast&.add_arg(tokens[i])
        end
      else
        raise "Unrecognized token: '#{tokens[i]}'"
      end
       
      i += 1
    end

    root
  end
  
end

# The interpreter, which walks the AST and evaluates as it goes.
# (Not used in this assignment, but available for reference).
class Interpreter
  def initialize
    @parser = Parser.new
  end
  def execute(file)
    asts = @parser.parse(file)
    asts.each do |ast|
      ast.evaluate if ast
    end
  end
end

# Compiles the source code into bytecode format
class Compiler
  def initialize
    @parser = Parser.new
  end
  def compile(scheme_file, bytecode_file)
    asts = @parser.parse(scheme_file)
    File.open(bytecode_file, 'w') do |out|
      asts.each do |ast|
        if ast then
          puts "Parsing #{ast}"
          bytecode = ast.to_bytecode
          out.puts bytecode
        end
      end
    end
  end
end


if __FILE__ == $0
  if ARGV.length < 2
    puts "Usage: ruby compiler.rb <scheme file> <bytecode file>"
    exit 1
  end

  source = ARGV[0]
  output = ARGV[1]

  comp = Compiler.new
  comp.compile(source, output)
end




# puts "\n=== TEST 1: (if #t (println 1) (println 2)) ==="
# test1 = AST.new('if', nil)
# test1.add_arg(AST.new('boolean', nil).tap { |b| b.add_arg(true) })
# test1.add_arg(AST.new('println', nil).tap { |p| p.add_arg(1) })
# test1.add_arg(AST.new('println', nil).tap { |p| p.add_arg(2) })
# test1.evaluate  # expected: prints 1
# puts "Bytecode:"
# puts test1.to_bytecode

# # Bytecode:
# # PUSH 1
# # JZ else_a548c039 -> if top of stack is 0 -> jump to else branch, but we have 1 (#0) -> continue the then 
# # PUSH 1
# # PRINT
# # JMP endif_5421f6fc
# # LABEL else_a548c039
# # PUSH 2
# # PRINT
# # LABEL endif_5421f6fc


# puts "\n=== TEST 2: (if #f (println 1) (println 2)) ==="
# test2 = AST.new('if', nil)
# test2.add_arg(AST.new('boolean', nil).tap { |b| b.add_arg(false) })
# test2.add_arg(AST.new('println', nil).tap { |p| p.add_arg(1) })
# test2.add_arg(AST.new('println', nil).tap { |p| p.add_arg(2) })
# test2.evaluate  # expected: prints 2
# puts "Bytecode:"
# puts test2.to_bytecode


# puts "\n=== TEST 3: (let ([x 4]) (println x)) ==="
# test3 = AST.new('let', nil)
# # bindings = [[name, expr]]
# test3.add_arg([["x", 4]])
# test3.add_arg(AST.new('println', nil).tap { |p| p.add_arg(AST.new('var', nil).tap { |v| v.add_arg('x') }) })
# test3.evaluate  # expected: prints 4
# puts "Bytecode:"
# puts test3.to_bytecode


# puts "\n=== TEST 4: (let ([x 4][y 2]) (println (+ x y))) ==="
# test4 = AST.new('let', nil)
# sum_expr = AST.new('+', nil)
# sum_expr.add_arg(AST.new('var', nil).tap { |v| v.add_arg('x') })
# sum_expr.add_arg(AST.new('var', nil).tap { |v| v.add_arg('y') })
# test4.add_arg([["x", 4], ["y", 2]])
# test4.add_arg(AST.new('println', nil).tap { |p| p.add_arg(sum_expr) })
# test4.evaluate  # expected: prints 6
# puts "Bytecode:"
# puts test4.to_bytecode

