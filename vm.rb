
# Available opcodes for our VM
PUSH_OP = /PUSH (\d+)/ # pushes a number (its argument) on to the stack.
PRINT_OP = /PRINT/ # pops the top number off of the stack and prints it
ADD_OP = /ADD/ # pops the top two elements off the stack, adds them, and puts the result back on to the stack
SUB_OP = /SUB/ # pops the top two elements off the stack, subtracts them, and ...
MUL_OP = /MUL/ # pops the top two elements off the stack, multiplies them, and ...
# #labels
# • Jump (JMP/JZ/JNZ) operations
# • STORE/LOAD operations
LABEL_OP = /^LABEL\s+(\w+)/
JMP_OP  = /^JMP\s+(\w+)/
JNZ_OP = /^JNZ\s+(\w+)/
JZ_OP = /^JZ\s+(\w+)/
LOAD_OP =/^LOAD\s+(\w+)/
STORE_OP = /^STORE\s+(\w+)/
# label means we mark the point so later on we know which point we jump to 
# we need 2 iteratEions:
# 1. collect all labels 
# 2. execute the code

class VirtualMachine
  def initialize
    @stack = []
    @labels ={}
    @variables={}
  end
  def exec(bytecode_file)
    # first iteration: get all labels
    # create hashmap to store label - index 
        file = File.readlines(bytecode_file)
        file.each_with_index do |ln,index| 
            if ln =~ LABEL_OP # if label operation -> put into hashmap with index
                name = $1   # first capture group
                @labels[name]=index
            end
        end
        
        # second iteration: execute code
        cnt = 0
        while cnt < file.length
            line = file[cnt].strip
            case line
            when PUSH_OP
                @stack.push(line.sub(PUSH_OP, '\1').to_i) # remove PUSH and get number then store in stack
            when PRINT_OP 
                v = @stack.pop #pop number from top of stack to print it out
                puts v
            when ADD_OP # (+ 1 2) => 1 + 2 => left + right
                right = @stack.pop
                left = @stack.pop
                @stack.push(left + right)
            when SUB_OP # (- 10 2) => 10 - 2 => lefT - right
                right = @stack.pop
                left = @stack.pop
                @stack.push(left - right)
            when MUL_OP 
                left = @stack.pop
                right = @stack.pop
                @stack.push(left * right)
            when LABEL_OP
                cnt +=1
                next
            # go to line with that label
            when JMP_OP
                name = $1
                cnt = @labels[name]
                next
            when JNZ_OP
                name = $1
                value = @stack.pop
                if value !=0
                    cnt = @labels[name]
                    next
                end
            when JZ_OP
                name = $1
                value = @stack.pop
                if value ==0
                    cnt = @labels[name]
                    next
                end
            # Pop the value on top of the stack and store it in variable
            when STORE_OP
                name = $1
                @variables[name]= @stack.pop()
            # look for value and put in the stack
            # ex: x has value 10 -> load x -> 10 is added to stack
            when LOAD_OP
                name = $1
                val = @variables[name]
                raise "Undefined variable: #{name}" if val.nil?
                @stack.push(val)
            else
            raise "Unrecognized command: '#{line}'"
            end
            cnt+=1
        end
    end
end

if ARGV.length < 1
  puts "Usage: ruby vm.rb <bytecode file>"
  exit 1
end

source = ARGV[0]

vm = VirtualMachine.new
vm.exec(source)

